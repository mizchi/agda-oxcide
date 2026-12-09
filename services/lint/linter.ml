type code = Trailing_whitespace | Missing_final_newline | Visible_goal

type diagnostic = {
  code : code;
  start : int;
  length : int;
  line : int;
  column : int;
  message : string;
  fix : Formatter.edit option;
}

type report = { diagnostics : diagnostic list; total : int; omitted : int }

let clean report = report.total = 0

let inspect ?(max_diagnostics = 64) tokens =
  if max_diagnostics < 0 then
    invalid_arg "Linter.inspect: negative diagnostic limit";
  let edits = ref (Formatter.plan tokens) in
  let diagnostics = ref [] in
  let total = ref 0 in
  let source = Source.text (Lexer.source tokens) in
  let add index code start length message fix =
    if !total < max_diagnostics then (
      let token = Lexer.token tokens index in
      let position = ref token.#start in
      let column = ref token.#column in
      while !position < start do
        let decoded = Utf8.decode source ~offset:!position in
        column :=
          !column
          + if decoded.#scalar = 9 then 8 - ((!column - 1) land 7) else 1;
        position := !position + decoded.#width
      done;
      diagnostics :=
        {
          code;
          start;
          length;
          line = token.#line;
          column = !column;
          message;
          fix;
        }
        :: !diagnostics);
    incr total
  in
  for index = 0 to Lexer.count tokens do
    (match !edits with
    | edit :: rest when edit.Formatter.token = index ->
        let code, message =
          if edit.removed = 0 then
            (Missing_final_newline, "missing final newline")
          else (Trailing_whitespace, "trailing whitespace")
        in
        add index code edit.start edit.removed message (Some edit);
        edits := rest
    | _ -> ());
    let token = Lexer.token tokens index in
    if token.#kind = Lexer.Hole then
      add index Visible_goal token.#start token.#length "visible unsolved goal"
        None
  done;
  {
    diagnostics = List.rev !diagnostics;
    total = !total;
    omitted = max 0 (!total - max_diagnostics);
  }
