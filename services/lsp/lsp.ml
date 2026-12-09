type phase = Created | Running | Shutdown | Exited of int

type t = {
  workspace : Workspace.t;
  mutable phase : phase;
  mutable proof_actions : bool;
}

type step = { messages : Json.t list; exit_code : int option }

exception Request_error of int * string

let create ?workspace () =
  let workspace =
    match workspace with Some value -> value | None -> Workspace.create ()
  in
  { workspace; phase = Created; proof_actions = false }

let invalid message = raise (Request_error (-32602, message))

let resource () =
  raise (Request_error (-32001, "request resource budget exhausted"))

let object_ = Json.object_

let require_object = function
  | Json.Object _ as value -> value
  | _ -> invalid "expected an object"

let required value name =
  match Json.member value name with
  | Some value -> value
  | None -> invalid ("missing field: " ^ name)

let text = function
  | Json.String value -> value
  | _ -> invalid "expected a string"

let integer value =
  match Json.integer value with
  | Some value when value >= -2147483648 && value <= 2147483647 -> value
  | _ -> invalid "expected a signed 32-bit integer"

let params (request : Json_rpc.request) =
  match request.params with
  | Some value -> require_object value
  | None -> invalid "missing parameters"

let bounded_text value =
  let length = ref (min 4096 (String.length value)) in
  if !length < String.length value then
    while !length > 0 && Char.code value.[!length] land 0xc0 = 0x80 do
      decr length
    done;
  if !length = String.length value then value else String.sub value 0 !length

let point line character =
  object_ [ ("line", Json.int line); ("character", Json.int character) ]

let zero_range = object_ [ ("start", point 0 0); ("end", point 0 0) ]

let range document start length =
  let index = Workspace.positions document in
  let first = Text_index.position index ~offset:start in
  let last = Text_index.position index ~offset:(start + length) in
  object_
    [
      ("start", point first.#line first.#character);
      ("end", point last.#line last.#character);
    ]

let diagnostic document ~severity ~start ~length message =
  object_
    [
      ("range", range document start length);
      ("severity", Json.int severity);
      ("source", Json.string "agx");
      ("message", Json.string (bounded_text message));
    ]

let publish ~uri ?version diagnostics =
  Json_rpc.notification ~method_:"textDocument/publishDiagnostics"
    (object_
       ([ ("uri", Json.string uri); ("diagnostics", Json.array diagnostics) ]
       @
       match version with
       | None -> []
       | Some version -> [ ("version", Json.int version) ]))

let diagnostics document =
  let messages =
    try
      let checked =
        match Workspace.check document with
        | Ok _ -> []
        | Error (error : Check.diagnostic) ->
            [
              diagnostic document ~severity:1 ~start:error.start
                ~length:error.length error.message;
            ]
      in
      let linted =
        match Workspace.lint document with
        | Error _ -> []
        | Ok report ->
            List.map
              (fun (error : Linter.diagnostic) ->
                diagnostic document ~severity:2 ~start:error.start
                  ~length:error.length error.message)
              report.diagnostics
      in
      checked @ linted
    with Text_index.Resource_exhausted ->
      [
        object_
          [
            ("range", zero_range);
            ("severity", Json.int 1);
            ("source", Json.string "agx");
            ("message", Json.string "position index resource budget exhausted");
          ];
      ]
  in
  publish ~uri:(Workspace.uri document)
    ~version:(Workspace.version document)
    messages

let document session value =
  let identifier = require_object (required value "textDocument") in
  let uri = text (required identifier "uri") in
  match Workspace.find session.workspace ~uri with
  | Some document -> (identifier, document)
  | None -> invalid "document is not open; reopen it before requesting analysis"

let object_path value path =
  List.fold_left
    (fun value name ->
      match Json.member value name with
      | None -> object_ []
      | Some value -> require_object value)
    value path

let supports_proof_actions capabilities =
  let workspace = object_path capabilities [ "workspace"; "workspaceEdit" ] in
  let versioned =
    match Json.member workspace "documentChanges" with
    | None | Some (Json.Bool false) -> false
    | Some (Json.Bool true) -> true
    | _ -> invalid "expected documentChanges boolean"
  in
  let actions = object_path capabilities [ "textDocument"; "codeAction" ] in
  let literals =
    match Json.member actions "codeActionLiteralSupport" with
    | None -> false
    | Some value ->
        ignore (require_object value);
        true
  in
  versioned && literals

let initialize session request =
  let value = params request in
  let capabilities = require_object (required value "capabilities") in
  session.proof_actions <- supports_proof_actions capabilities;
  session.phase <- Running;
  object_
    [
      ( "capabilities",
        object_
          ([
             ("positionEncoding", Json.string "utf-16");
             ( "textDocumentSync",
               object_ [ ("openClose", Json.bool true); ("change", Json.int 1) ]
             );
             ("documentFormattingProvider", Json.bool true);
             ("documentSymbolProvider", Json.bool true);
           ]
          @
          if session.proof_actions then
            [ ("codeActionProvider", Json.bool true) ]
          else []) );
      ( "serverInfo",
        object_
          [
            ("name", Json.string "agx"); ("version", Json.string "development");
          ] );
    ]

let did_open session value =
  let item = require_object (required value "textDocument") in
  let uri = text (required item "uri") in
  let version = integer (required item "version") in
  if text (required item "languageId") <> "agda" then
    invalid "expected Agda document";
  let source = Source.of_string (text (required item "text")) in
  diagnostics (Workspace.open_document session.workspace ~uri ~version source)

let did_change session value =
  let identifier, document = document session value in
  (* A rejected new snapshot cannot leave the old one available as if it were
     synchronized. Stale older messages above leave the current snapshot alone. *)
  try
    let version = integer (required identifier "version") in
    if version <= Workspace.version document then raise Workspace.Stale_version;
    let changes =
      match required value "contentChanges" with
      | Json.Array changes -> changes
      | _ -> invalid "expected contentChanges array"
    in
    let rec latest remaining last = function
      | [] -> last
      | change :: rest ->
          if remaining = 0 then resource ();
          let change = require_object change in
          if
            Json.member change "range" <> None
            || Json.member change "rangeLength" <> None
          then invalid "only full-text synchronization is supported";
          latest (remaining - 1) (Some (text (required change "text"))) rest
    in
    let source =
      match latest 4096 None changes with
      | None -> Workspace.source document
      | Some value -> Source.of_string value
    in
    Workspace.change session.workspace document ~version source;
    diagnostics document
  with
  | Workspace.Stale_version -> raise Workspace.Stale_version
  | Request_error (code, message) ->
      Workspace.close session.workspace document;
      raise (Request_error (code, message ^ "; reopen the document"))
  | error ->
      Workspace.close session.workspace document;
      raise error

let did_close session value =
  let _, document = document session value in
  let uri = Workspace.uri document in
  Workspace.close session.workspace document;
  publish ~uri []

let checked_tool = function
  | Ok value -> value
  | Error (error : Check.diagnostic) ->
      raise
        (Request_error
           ( (if error.kind = Check.Resource then -32001 else -32803),
             bounded_text error.message ))

let formatting session value =
  let _, document = document session value in
  let options = require_object (required value "options") in
  if integer (required options "tabSize") <= 0 then
    invalid "tabSize must be positive";
  (match required options "insertSpaces" with
  | Json.Bool _ -> ()
  | _ -> invalid "expected insertSpaces boolean");
  let edits = checked_tool (Workspace.format document) in
  if List.length edits > 4096 then resource ();
  Json.array
    (List.map
       (fun (edit : Formatter.edit) ->
         object_
           [
             ("range", range document edit.start edit.removed);
             ("newText", Json.string edit.inserted);
           ])
       edits)

let symbols session value =
  let _, document = document session value in
  match Workspace.surface document with
  | Error error when error.kind = Check.Resource -> resource ()
  | Error _ -> Json.array []
  | Ok syntax ->
      let declarations = Surface.declarations syntax in
      if List.length declarations > 1024 then resource ();
      let tokens = Surface.tokens syntax in
      let source = Workspace.source document in
      let remaining = ref (1024 * 1024) in
      Json.array
        (List.map
           (fun (declaration : Surface.declaration) ->
             let token = Lexer.token tokens declaration.name in
             if token.#length > !remaining then resource ();
             remaining := !remaining - token.#length;
             let name =
               Option.get
                 (Source.slice source ~start:token.#start ~length:token.#length)
             in
             object_
               [
                 ("name", Json.string name);
                 ("kind", Json.int 12);
                 ( "location",
                   object_
                     [
                       ("uri", Json.string (Workspace.uri document));
                       ("range", range document token.#start token.#length);
                     ] );
               ])
           declarations)

type selected_range = {
  first_line : int;
  first_column : int;
  last_line : int;
  last_column : int;
}

let selected_range value =
  let value = require_object value in
  let position name =
    let value = require_object (required value name) in
    let line = integer (required value "line") in
    let column = integer (required value "character") in
    if line < 0 || column < 0 then invalid "negative editor position";
    (line, column)
  in
  let first_line, first_column = position "start" in
  let last_line, last_column = position "end" in
  if
    first_line > last_line
    || (first_line = last_line && first_column > last_column)
  then invalid "reversed editor range";
  { first_line; first_column; last_line; last_column }

let touches document selection (token : Lexer.token) =
  let index = Workspace.positions document in
  let first = Text_index.position index ~offset:token.#start in
  let last = Text_index.position index ~offset:(token.#start + token.#length) in
  let before left_line left_column right_line right_column =
    left_line < right_line
    || (left_line = right_line && left_column < right_column)
  in
  if
    selection.first_line = selection.last_line
    && selection.first_column = selection.last_column
  then
    not
      (before selection.last_line selection.last_column first.#line
         first.#character
      || before last.#line last.#character selection.first_line
           selection.first_column)
  else
    before first.#line first.#character selection.last_line
      selection.last_column
    && before selection.first_line selection.first_column last.#line
         last.#character

let wants_quickfix context =
  let context = require_object context in
  (match required context "diagnostics" with
  | Json.Array _ -> ()
  | _ -> invalid "expected diagnostics array");
  match Json.member context "only" with
  | None -> true
  | Some (Json.Array kinds) ->
      List.fold_left
        (fun accepts kind ->
          let kind = text kind in
          accepts || kind = "" || kind = "quickfix")
        false kinds
  | _ -> invalid "expected code action kinds array"

let proof_actions session value =
  let _, document = document session value in
  let selection = selected_range (required value "range") in
  if not (wants_quickfix (required value "context")) then Json.array []
  else
    match Workspace.prove document with
    | Error error when error.kind = Check.Resource -> resource ()
    | Error _ -> Json.array []
    | Ok result ->
        let tokens = Surface.tokens (Check.syntax result.checked) in
        if
          not
            (List.exists
               (fun (solution : Prover.solution) ->
                 touches document selection (Lexer.token tokens solution.token))
               result.solutions)
        then Json.array []
        else
          let remaining = ref (1024 * 1024) in
          let edits =
            List.map
              (fun (solution : Prover.solution) ->
                if String.length solution.replacement > !remaining then
                  resource ();
                remaining := !remaining - String.length solution.replacement;
                let token = Lexer.token tokens solution.token in
                object_
                  [
                    ("range", range document token.#start token.#length);
                    ("newText", Json.string solution.replacement);
                  ])
              result.solutions
          in
          let document_edit =
            object_
              [
                ( "textDocument",
                  object_
                    [
                      ("uri", Json.string (Workspace.uri document));
                      ("version", Json.int (Workspace.version document));
                    ] );
                ("edits", Json.array edits);
              ]
          in
          Json.array
            [
              object_
                [
                  ("title", Json.string "Fill checked goals in this document");
                  ("kind", Json.string "quickfix");
                  ( "edit",
                    object_
                      [ ("documentChanges", Json.array [ document_edit ]) ] );
                ];
            ]

let log message =
  Json_rpc.notification ~method_:"window/logMessage"
    (object_
       [ ("type", Json.int 1); ("message", Json.string (bounded_text message)) ])

let is_notification = function
  | "initialized" | "exit" | "textDocument/didOpen" | "textDocument/didChange"
  | "textDocument/didClose" | "$/cancelRequest" | "$/setTrace" ->
      true
  | _ -> false

let dispatch session (request : Json_rpc.request) =
  let notification = request.id = None in
  let reply value =
    match request.id with
    | None -> []
    | Some id -> [ Json_rpc.response ~id value ]
  in
  let reject code message =
    match request.id with
    | None -> [ log message ]
    | Some id -> [ Json_rpc.error ~id ~code message ]
  in
  try
    (match request.id with
    | None | Some (Json.String _) -> ()
    | Some (Json.Number _ as value) -> (
        match Json.integer value with
        | Some value when value >= -2147483648 && value <= 2147483647 -> ()
        | _ -> raise (Request_error (-32600, "invalid LSP request ID")))
    | _ -> raise (Request_error (-32600, "invalid LSP request ID")));
    if request.method_ = "exit" && notification then (
      let code = if session.phase = Shutdown then 0 else 1 in
      session.phase <- Exited code;
      [])
    else
      match session.phase with
      | Exited _ -> []
      | Created ->
          if request.method_ = "initialize" && not notification then
            reply (initialize session request)
          else if notification then []
          else reject (-32002) "server is not initialized"
      | Shutdown ->
          if notification then [] else reject (-32600) "server is shut down"
      | Running -> (
          if is_notification request.method_ && not notification then
            raise (Request_error (-32600, "method requires a notification"));
          match request.method_ with
          | "initialized" | "$/cancelRequest" | "$/setTrace" -> []
          | "textDocument/didOpen" -> [ did_open session (params request) ]
          | "textDocument/didChange" -> [ did_change session (params request) ]
          | "textDocument/didClose" -> [ did_close session (params request) ]
          | "shutdown" when not notification ->
              session.phase <- Shutdown;
              reply Json.null
          | "textDocument/formatting" when not notification ->
              reply (formatting session (params request))
          | "textDocument/documentSymbol" when not notification ->
              reply (symbols session (params request))
          | "textDocument/codeAction"
            when (not notification) && session.proof_actions ->
              reply (proof_actions session (params request))
          | "initialize" -> reject (-32600) "server is already initialized"
          | _ ->
              if notification then []
              else reject (-32601) "method is not implemented")
  with
  | Request_error (code, message) -> reject code message
  | Json.Duplicate_member name ->
      reject (-32602) ("duplicate field: " ^ bounded_text name)
  | Workspace.Stale_version -> reject (-32602) "stale document version ignored"
  | Workspace.Already_open -> reject (-32602) "document is already open"
  | Workspace.Closed_document -> reject (-32602) "document is closed"
  | Workspace.Resource_exhausted _ | Text_index.Resource_exhausted
  | Json.Resource_exhausted ->
      reject (-32001)
        "request resource budget exhausted; reopen any rejected document update"
  | Invalid_argument message -> reject (-32602) (bounded_text message)

let step session messages =
  {
    messages;
    exit_code =
      (match session.phase with Exited code -> Some code | _ -> None);
  }

let handle session value =
  let messages =
    try dispatch session (Json_rpc.request value)
    with Json_rpc.Invalid_request ->
      [ Json_rpc.error ~id:Json.null ~code:(-32600) "invalid request" ]
  in
  step session messages

let receive session body =
  try handle session (Json.parse body) with
  | Json.Error _ ->
      step session
        [ Json_rpc.error ~id:Json.null ~code:(-32700) "invalid JSON" ]
  | Json.Resource_exhausted ->
      step session
        [
          Json_rpc.error ~id:Json.null ~code:(-32001)
            "message resource budget exhausted";
        ]

let encode message =
  try Json.render message
  with Json.Resource_exhausted ->
    let fallback =
      match Json.member message "id" with
      | Some id ->
          Json_rpc.error ~id ~code:(-32001) "response resource budget exhausted"
      | None -> log "notification resource budget exhausted"
    in
    Json.render fallback

let serve input output =
  let session = create () in
  let rec loop () =
    match Json_rpc.read input with
    | None -> 1
    | Some body -> (
        let result = receive session body in
        List.iter
          (fun message -> Json_rpc.write output (encode message))
          result.messages;
        match result.exit_code with Some code -> code | None -> loop ())
  in
  loop ()
