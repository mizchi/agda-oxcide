type t = { syntax : Surface.t; semantics : Elaborator.t }
type kind = Lexical | Syntax | Typing | Resource

type diagnostic = {
  kind : kind;
  start : int;
  length : int;
  line : int;
  column : int;
  message : string;
}

let declarations result = Elaborator.declarations result.semantics
let syntax result = result.syntax

let remaining_steps result =
  Typing.remaining_steps (Elaborator.typing result.semantics)

(* Used only on a lexical failure, once per request. Normal checking reads the
   positions already stored on tokens. Byte offsets remain the diagnostic origin. *)
let location source offset =
  let bytes = Source.text source in
  let position = ref 0 in
  let line = ref 1 in
  let column = ref 1 in
  while !position < offset do
    let decoded = Utf8.decode bytes ~offset:!position in
    if decoded.#scalar = 13 || decoded.#scalar = 10 then (
      incr line;
      column := 1;
      if
        decoded.#scalar = 13
        && !position + 1 < offset
        && bytes.[!position + 1] = '\n'
      then incr position)
    else if decoded.#scalar = 9 then
      column := !column + 8 - ((!column - 1) land 7)
    else if !position <> 0 || decoded.#scalar <> 0xfeff then incr column;
    position := !position + decoded.#width
  done;
  (!line, !column)

let at_token tokens kind index message =
  let token = Lexer.token tokens index in
  Error
    {
      kind;
      start = token.#start;
      length = token.#length;
      line = token.#line;
      column = token.#column;
      message;
    }

let lexical_message = function
  | Lexer.Invalid_utf8 -> "invalid UTF-8 byte sequence"
  | Lexer.Control_character -> "unexpected control character"
  | Lexer.Invalid_name -> "invalid Agda name"
  | Lexer.Unterminated_comment -> "unterminated block comment"
  | Lexer.Unterminated_literal -> "unterminated literal"
  | Lexer.Unterminated_hole -> "unterminated goal"

let lexical_diagnostic tokens =
  match Lexer.diagnostics tokens with
  | diagnostic :: _ ->
      let line, column = location (Lexer.source tokens) diagnostic.start in
      Some
        {
          kind = Lexical;
          start = diagnostic.start;
          length = diagnostic.length;
          line;
          column;
          message = lexical_message diagnostic.error;
        }
  | [] when Lexer.has_errors tokens ->
      Some
        {
          kind = Lexical;
          start = 0;
          length = 0;
          line = 1;
          column = 1;
          message = "source contains lexical errors";
        }
  | [] -> None

let guard action =
  try action ()
  with
  | Lexer.Resource_exhausted _ | Surface.Resource_exhausted
  | Elaborator.Resource_exhausted | Typing.Resource_exhausted _
  | Interner.Resource_exhausted _ | Interner.Capacity_exhausted
  ->
    Error
      {
        kind = Resource;
        start = 0;
        length = 0;
        line = 1;
        column = 1;
        message = "checking resource budget exhausted";
      }

let scan ?max_bytes source = guard (fun () -> Ok (Lexer.scan ?max_bytes source))

let parse tokens =
  guard (fun () ->
      match lexical_diagnostic tokens with
      | Some diagnostic -> Error diagnostic
      | None -> (
          try Ok (Surface.parse tokens)
          with Surface.Error diagnostic ->
            at_token tokens Syntax diagnostic.token diagnostic.message))

let from_surface ?(max_steps = 1_000_000) ?solve syntax =
  let tokens = Surface.tokens syntax in
  guard (fun () ->
      match lexical_diagnostic tokens with
      | Some diagnostic -> Error diagnostic
      | None -> (
          try
            let semantics = Elaborator.check ~max_steps ?solve syntax in
            Ok { syntax; semantics }
          with Elaborator.Error diagnostic ->
            at_token tokens Typing diagnostic.token diagnostic.message))

let run ?max_bytes ?max_steps ?solve source =
  Result.bind (scan ?max_bytes source) (fun tokens ->
      Result.bind (parse tokens) (from_surface ?max_steps ?solve))
