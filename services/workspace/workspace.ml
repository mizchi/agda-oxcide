type resource =
  | Source_bytes
  | Total_bytes
  | Documents
  | Uri_identities
  | Uri_bytes

exception Resource_exhausted of resource
exception Already_open
exception Closed_document
exception Stale_version

type document = {
  owner : unit ref;
  engine : Incremental.engine;
  uri : string;
  identity : int;
  mutable version : int;
  mutable open_ : bool;
  mutable bytes : int;
  input : Source.t Incremental.input;
  tokens : (Lexer.t, Check.diagnostic) result Incremental.query;
  surface : (Surface.t, Check.diagnostic) result Incremental.query;
  checked : (Check.t, Check.diagnostic) result Incremental.query;
  formatted : (Formatter.edit list, Check.diagnostic) result Incremental.query;
  linted : (Linter.report, Check.diagnostic) result Incremental.query;
  proved : (Prover.t, Check.diagnostic) result Incremental.query;
  positions : Text_index.t Incremental.query;
}

type t = {
  owner : unit ref;
  engine : Incremental.engine;
  uris : Interner.t;
  documents : document option array;
  max_documents : int;
  max_source_bytes : int;
  max_total_bytes : int;
  max_steps : int;
  mutable open_count : int;
  mutable bytes : int;
}

let create ?(max_documents = 128) ?(max_uris = 4096)
    ?(max_source_bytes = 16 * 1024 * 1024) ?(max_total_bytes = 64 * 1024 * 1024)
    ?(max_steps = 1_000_000) () =
  if
    max_documents < 0 || max_uris < 0 || max_source_bytes < 0
    || max_total_bytes < 0 || max_steps < 0
  then invalid_arg "Workspace.create: negative limit";
  {
    owner = ref ();
    engine = Incremental.create ();
    uris =
      Interner.create_with_limits ~capacity:max_uris
        ~max_bytes:(2 * 1024 * 1024)
        ~max_length:8192 ~max_bucket_length:64;
    documents = Array.make max_uris None;
    max_documents;
    max_source_bytes;
    max_total_bytes;
    max_steps;
    open_count = 0;
    bytes = 0;
  }

let uri_source uri =
  if String.length uri > 8192 then raise (Resource_exhausted Uri_bytes);
  if uri = "" || not (Utf8.valid uri) then invalid_arg "Workspace: invalid URI";
  Source.of_string uri

let find workspace ~uri =
  let source = uri_source uri in
  match
    Interner.lookup workspace.uris source ~start:0 ~length:(String.length uri)
  with
  | None -> None
  | Some symbol -> workspace.documents.(Interner.index workspace.uris symbol)

let check_size workspace ~replacing source =
  let bytes = Source.length source in
  if bytes > workspace.max_source_bytes then
    raise (Resource_exhausted Source_bytes);
  if bytes > workspace.max_total_bytes - (workspace.bytes - replacing) then
    raise (Resource_exhausted Total_bytes)

let tooling_limit () =
  Error
    {
      Check.kind = Check.Resource;
      start = 0;
      length = 0;
      line = 1;
      column = 1;
      message = "tooling resource budget exhausted";
    }

let with_tokens tokens action =
  Result.bind tokens (fun tokens ->
      match Check.lexical_diagnostic tokens with
      | Some diagnostic -> Error diagnostic
      | None -> (
          try Ok (action tokens)
          with Formatter.Resource_exhausted -> tooling_limit ()))

let open_document workspace ~uri ~version source =
  if version < 0 then invalid_arg "Workspace.open_document: negative version";
  let spelling = uri_source uri in
  if Option.is_some (find workspace ~uri) then raise Already_open;
  if workspace.open_count = workspace.max_documents then
    raise (Resource_exhausted Documents);
  check_size workspace ~replacing:0 source;
  let symbol =
    try
      Interner.intern workspace.uris spelling ~start:0
        ~length:(String.length uri)
    with
    | Interner.Capacity_exhausted -> raise (Resource_exhausted Uri_identities)
    | Interner.Resource_exhausted _ -> raise (Resource_exhausted Uri_bytes)
  in
  let engine = workspace.engine in
  let max_bytes = workspace.max_source_bytes in
  let max_steps = workspace.max_steps in
  let input =
    Incremental.input engine
      ~equal:(fun left right -> Source.text left = Source.text right)
      source
  in
  let derive compute = Incremental.derive engine ~equal:( == ) compute in
  let tokens =
    derive (fun reader ->
        Check.scan ~max_bytes
          (Incremental.read reader (Incremental.source input)))
  in
  let surface =
    derive (fun reader ->
        Result.bind (Incremental.read reader tokens) Check.parse)
  in
  let checked =
    derive (fun reader ->
        Result.bind
          (Incremental.read reader surface)
          (Check.from_surface ~max_steps))
  in
  let proved =
    derive (fun reader ->
        Result.bind
          (Incremental.read reader surface)
          (Prover.from_surface ~max_steps))
  in
  let formatted =
    derive (fun reader ->
        with_tokens (Incremental.read reader tokens) Formatter.plan)
  in
  let linted =
    derive (fun reader ->
        with_tokens (Incremental.read reader tokens) Linter.inspect)
  in
  let positions =
    derive (fun reader ->
        Text_index.create ~max_bytes
          (Incremental.read reader (Incremental.source input)))
  in
  let document =
    {
      owner = workspace.owner;
      engine;
      uri = Interner.text workspace.uris symbol;
      identity = Interner.index workspace.uris symbol;
      version;
      open_ = true;
      bytes = Source.length source;
      input;
      tokens;
      surface;
      checked;
      formatted;
      linted;
      proved;
      positions;
    }
  in
  workspace.documents.(document.identity) <- Some document;
  workspace.open_count <- workspace.open_count + 1;
  workspace.bytes <- workspace.bytes + document.bytes;
  document

let ensure_open document = if not document.open_ then raise Closed_document

let ensure_owner workspace (document : document) =
  if workspace.owner != document.owner then
    invalid_arg "Workspace: foreign document";
  ensure_open document

let change workspace document ~version source =
  ensure_owner workspace document;
  if version <= document.version then raise Stale_version;
  check_size workspace ~replacing:document.bytes source;
  Incremental.set workspace.engine document.input source;
  workspace.bytes <- workspace.bytes - document.bytes + Source.length source;
  document.bytes <- Source.length source;
  document.version <- version

let close workspace document =
  ensure_owner workspace document;
  workspace.documents.(document.identity) <- None;
  workspace.open_count <- workspace.open_count - 1;
  workspace.bytes <- workspace.bytes - document.bytes;
  document.open_ <- false

let uri (document : document) = document.uri

let version document =
  ensure_open document;
  document.version

let read document query =
  ensure_open document;
  Incremental.get document.engine query

let source document = read document (Incremental.source document.input)
let tokens document = read document document.tokens
let surface document = read document document.surface
let check document = read document document.checked
let format document = read document document.formatted
let lint document = read document document.linted
let prove document = read document document.proved
let positions document = read document document.positions

type statistics = { scans : int; parses : int; checks : int; proofs : int }

let statistics document =
  ensure_open document;
  {
    scans = Incremental.executions document.tokens;
    parses = Incremental.executions document.surface;
    checks = Incremental.executions document.checked;
    proofs = Incremental.executions document.proved;
  }
