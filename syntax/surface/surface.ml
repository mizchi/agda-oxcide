type visibility = Explicit | Implicit
type binder = { name : int option; visibility : visibility }

type expression = { tokens : Lexer.t; first : int; last : int; form : form }

and form =
  | Name of int
  | Universe of int
  | Goal
  | Group of expression
  | Function of binder * expression * expression
  | Lambda of binder * expression
  | Application of visibility * expression * expression

type declaration = {
  name : int;
  signature : expression;
  parameters : binder list;
  body : expression;
}

type t = {
  tokens : Lexer.t;
  declarations : declaration list;
  tree : Tree.green Lazy.t;
  module_name : int list;
}

type diagnostic = { token : int; message : string }

exception Error of diagnostic
exception Resource_exhausted

type cursor = {
  tokens : Lexer.t;
  mutable position : int;
  mutable nodes : int;
  max_nodes : int;
  max_depth : int;
}

let tokens (file : t) = file.tokens
let declarations file = file.declarations
let tree file = Lazy.force file.tree
let module_name file = file.module_name

let peek cursor =
  while Lexer.is_trivia (Lexer.token cursor.tokens cursor.position).#kind do
    cursor.position <- cursor.position + 1
  done;
  Lexer.token cursor.tokens cursor.position

let fail cursor message =
  let _ = peek cursor in
  raise (Error { token = cursor.position; message })

let take cursor =
  let _ = peek cursor in
  let index = cursor.position in
  cursor.position <- index + 1;
  index

let accept cursor kind =
  if (peek cursor).#kind = kind then (
    ignore (take cursor);
    true)
  else false

let expect cursor kind =
  if not (accept cursor kind) then
    fail cursor ("expected " ^ Lexer.kind_name kind)

let word cursor text =
  let _ = peek cursor in
  Lexer.matches cursor.tokens cursor.position text

let node cursor first last form =
  if cursor.nodes = cursor.max_nodes then raise Resource_exhausted;
  cursor.nodes <- cursor.nodes + 1;
  { tokens = cursor.tokens; first; last; form }

let binder cursor visibility =
  match (peek cursor).#kind with
  | Lexer.Name -> { name = Some (take cursor); visibility }
  | Lexer.Underscore ->
      ignore (take cursor);
      { name = None; visibility }
  | _ -> fail cursor "expected a binder name"

let at_boundary cursor floor line =
  let token = peek cursor in
  token.#kind = Lexer.End
  ||
  match floor with
  | Some column -> token.#line > line && token.#column <= column
  | None -> false

let universe tokens index =
  if Lexer.matches tokens index "Set" then Some 0
  else
    let token = Lexer.token tokens index in
    let bytes = Source.text (Lexer.source tokens) in
    if
      token.#length <= 3
      || not
           (Source.equal_slice (Lexer.source tokens) ~start:token.#start
              (Source.of_string "Set") ~other_start:0 ~length:3)
    then None
    else
      let position = ref (token.#start + 3) in
      let level = ref 0 in
      let valid = ref true in
      while !position < token.#start + token.#length do
        let decoded = Utf8.decode bytes ~offset:!position in
        if decoded.#scalar < 0x2080 || decoded.#scalar > 0x2089 then
          valid := false
        else if !level <= 1024 then
          level := min 1025 ((!level * 10) + decoded.#scalar - 0x2080);
        position := !position + decoded.#width
      done;
      if !valid && !level >= 1024 then
        raise (Error { token = index; message = "universe level too large" });
      if !valid then Some !level else None

let rec expression cursor depth floor line =
  if depth > cursor.max_depth then raise Resource_exhausted;
  if at_boundary cursor floor line then fail cursor "expected an expression";
  let left = application cursor (depth + 1) floor line in
  if (not (at_boundary cursor floor line)) && accept cursor Lexer.Arrow then
    let right = expression cursor (depth + 1) floor line in
    node cursor left.first right.last
      (Function ({ name = None; visibility = Explicit }, left, right))
  else left

and application cursor depth floor line =
  let result = ref (atom cursor depth floor line) in
  let running = ref true in
  while !running && not (at_boundary cursor floor line) do
    match (peek cursor).#kind with
    | Lexer.Name | Lexer.Left_paren | Lexer.Hole | Lexer.Underscore ->
        let argument = atom cursor (depth + 1) floor line in
        result :=
          node cursor !result.first argument.last
            (Application (Explicit, !result, argument))
    | Lexer.Left_brace ->
        ignore (take cursor);
        let argument = expression cursor (depth + 1) None line in
        expect cursor Lexer.Right_brace;
        result :=
          node cursor !result.first cursor.position
            (Application (Implicit, !result, argument))
    | _ -> running := false
  done;
  !result

and atom cursor depth floor line =
  if depth > cursor.max_depth then raise Resource_exhausted;
  let token = peek cursor in
  let first = cursor.position in
  match token.#kind with
  | Lexer.Name ->
      ignore (take cursor);
      let form =
        match universe cursor.tokens first with
        | Some level -> Universe level
        | None -> Name first
      in
      node cursor first cursor.position form
  | Lexer.Hole | Lexer.Underscore ->
      ignore (take cursor);
      node cursor first cursor.position Goal
  | Lexer.Lambda ->
      ignore (take cursor);
      let binders = ref [] in
      while (peek cursor).#kind <> Lexer.Arrow do
        if at_boundary cursor floor line then
          fail cursor "expected a lambda body";
        let parameter =
          if accept cursor Lexer.Left_brace then (
            let parameter = binder cursor Implicit in
            expect cursor Lexer.Right_brace;
            parameter)
          else binder cursor Explicit
        in
        binders := parameter :: !binders
      done;
      if !binders = [] then fail cursor "a lambda needs a binder";
      ignore (take cursor);
      let body = expression cursor (depth + 1) floor line in
      List.fold_left
        (fun body parameter ->
          node cursor first body.last (Lambda (parameter, body)))
        body !binders
  | Lexer.Left_brace ->
      ignore (take cursor);
      let parameter = binder cursor Implicit in
      expect cursor Lexer.Colon;
      let domain = expression cursor (depth + 1) None line in
      expect cursor Lexer.Right_brace;
      expect cursor Lexer.Arrow;
      let codomain = expression cursor (depth + 1) floor line in
      node cursor first codomain.last (Function (parameter, domain, codomain))
  | Lexer.Left_paren ->
      ignore (take cursor);
      let after_open = cursor.position in
      let parameter =
        if
          (peek cursor).#kind = Lexer.Name
          || (peek cursor).#kind = Lexer.Underscore
        then Some (binder cursor Explicit)
        else None
      in
      if Option.is_some parameter && accept cursor Lexer.Colon then (
        let domain = expression cursor (depth + 1) None line in
        expect cursor Lexer.Right_paren;
        expect cursor Lexer.Arrow;
        let codomain = expression cursor (depth + 1) floor line in
        node cursor first codomain.last
          (Function (Option.get parameter, domain, codomain)))
      else (
        cursor.position <- after_open;
        let inner = expression cursor (depth + 1) None line in
        expect cursor Lexer.Right_paren;
        node cursor first cursor.position (Group inner))
  | _ ->
      fail cursor
        ("unsupported expression token: " ^ Lexer.kind_name token.#kind)

let pragma cursor =
  let index = take cursor in
  let text = Lexer.text cursor.tokens index in
  if not (String.ends_with ~suffix:"#-}" text) then
    fail cursor "malformed pragma";
  let body = String.sub text 3 (String.length text - 6) in
  let words =
    String.map (function '\n' | '\r' | '\t' -> ' ' | c -> c) body
    |> String.split_on_char ' '
    |> List.filter (fun word -> word <> "")
  in
  match words with
  | "OPTIONS" :: options
    when List.for_all
           (fun option -> option = "--safe" || option = "--without-K")
           options ->
      ()
  | _ ->
      raise
        (Error
           { token = index; message = "unsupported pragma or compiler option" })

let parse ?(max_depth = 128) ?(max_nodes = 100_000) tokens =
  if max_depth < 0 || max_nodes < 0 then
    invalid_arg "Surface.parse: negative limit";
  if Lexer.has_errors tokens then
    raise (Error { token = 0; message = "source contains lexical errors" });
  let cursor = { tokens; position = 0; nodes = 0; max_nodes; max_depth } in
  while (peek cursor).#kind = Lexer.Pragma do
    pragma cursor
  done;
  let module_name =
    if word cursor "module" then (
      ignore (take cursor);
      let component () =
        if
          (peek cursor).#kind <> Lexer.Name
          && (peek cursor).#kind <> Lexer.Underscore
        then fail cursor "expected a module name";
        take cursor
      in
      let names = ref [ component () ] in
      while accept cursor Lexer.Dot do
        names := component () :: !names
      done;
      if not (word cursor "where") then fail cursor "expected module where";
      ignore (take cursor);
      List.rev !names)
    else []
  in
  let reversed = ref [] in
  let column = (peek cursor).#column in
  while (peek cursor).#kind <> Lexer.End do
    let first = peek cursor in
    if first.#column <> column then
      fail cursor "inconsistent top-level indentation";
    if first.#kind <> Lexer.Name then fail cursor "unsupported declaration";
    let name = take cursor in
    expect cursor Lexer.Colon;
    let signature = expression cursor 0 (Some column) first.#line in
    let definition = peek cursor in
    if
      definition.#column <> column
      || definition.#line <= first.#line
      || not (Lexer.matches tokens cursor.position (Lexer.text tokens name))
    then fail cursor "expected a matching definition after its signature";
    ignore (take cursor);
    let parameters = ref [] in
    while (peek cursor).#kind <> Lexer.Equals do
      if at_boundary cursor (Some column) definition.#line then
        fail cursor "expected definition equals";
      let parameter =
        if accept cursor Lexer.Left_brace then (
          let parameter = binder cursor Implicit in
          expect cursor Lexer.Right_brace;
          parameter)
        else binder cursor Explicit
      in
      parameters := parameter :: !parameters
    done;
    ignore (take cursor);
    let body = expression cursor 0 (Some column) definition.#line in
    reversed :=
      { name; signature; parameters = List.rev !parameters; body } :: !reversed
  done;
  {
    tokens;
    declarations = List.rev !reversed;
    module_name;
    tree = lazy (Lexer.tree (Tree.create_store ~capacity:0) tokens);
  }
