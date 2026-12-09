type edit = { token : int; start : int; removed : int; inserted : string }

exception Invalid_source
exception Resource_exhausted

let plan ?(max_edits = 100_000) tokens =
  if max_edits < 0 then invalid_arg "Formatter.plan: negative edit limit";
  if Lexer.has_errors tokens then raise Invalid_source;
  let source = Source.text (Lexer.source tokens) in
  let edits = ref [] in
  let count = ref 0 in
  let retained = ref 0 in
  let last = ref Lexer.End in
  let add token start removed inserted =
    if !count = max_edits then raise Resource_exhausted;
    incr count;
    edits := { token; start; removed; inserted } :: !edits
  in
  for index = 0 to Lexer.count tokens - 1 do
    let token = Lexer.token tokens index in
    let finish = token.#start + token.#length in
    let kept = ref token.#length in
    let next = (Lexer.token tokens (index + 1)).#kind in
    if
      token.#kind = Lexer.Whitespace
      && (next = Lexer.Newline || next = Lexer.End)
    then (
      while
        !kept > 0
        && (source.[token.#start + !kept - 1] = ' '
           || source.[token.#start + !kept - 1] = '\t')
      do
        decr kept
      done;
      if !kept < token.#length then
        add index (token.#start + !kept) (finish - token.#start - !kept) "");
    retained := !retained + !kept;
    if !kept > 0 then last := token.#kind
  done;
  if !retained > 0 && !last <> Lexer.Newline then
    add (Lexer.count tokens) (String.length source) 0 "\n";
  List.rev !edits

let render ?max_edits tokens =
  let edits = plan ?max_edits tokens in
  let source = Source.text (Lexer.source tokens) in
  match edits with
  | [] -> source
  | _ ->
      if String.length source = Sys.max_string_length then
        raise Resource_exhausted;
      let builder =
        Builder.create ~initial_capacity:(String.length source)
          ~limit:(String.length source + 1)
      in
      let cursor = ref 0 in
      List.iter
        (fun edit ->
          Builder.append_slice builder source ~start:!cursor
            ~length:(edit.start - !cursor);
          Builder.append builder edit.inserted;
          cursor := edit.start + edit.removed)
        edits;
      Builder.append_slice builder source ~start:!cursor
        ~length:(String.length source - !cursor);
      Builder.contents builder
