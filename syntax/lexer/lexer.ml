type kind =
  | Name
  | Keyword
  | Decimal
  | String
  | Character
  | Whitespace
  | Newline
  | Bom
  | Line_comment
  | Block_comment
  | Pragma
  | Hole
  | Underscore
  | Left_paren
  | Right_paren
  | Left_brace
  | Right_brace
  | Dot
  | Semicolon
  | At
  | Colon
  | Equals
  | Arrow
  | Lambda
  | Forall
  | Bar
  | Invalid
  | End

type token = #{
  kind : kind;
  start : int;
  length : int;
  line : int;
  column : int;
}

type error =
  | Invalid_utf8
  | Control_character
  | Invalid_name
  | Unterminated_comment
  | Unterminated_literal
  | Unterminated_hole

type diagnostic = { error : error; start : int; length : int }
type resource = Source_bytes | Tokens | Nesting

exception Resource_exhausted of resource

type t = {
  source : Source.t;
  bytes : string;
  max_tokens : int;
  max_depth : int;
  max_diagnostics : int;
  mutable kinds : kind array;
  mutable starts : int array;
  mutable lengths : int array;
  mutable lines : int array;
  mutable columns : int array;
  mutable count : int;
  mutable position : int;
  mutable line : int;
  mutable column : int;
  mutable errors : diagnostic list;
  mutable error_count : int;
}

let source tokens = tokens.source
let count tokens = tokens.count
let diagnostics tokens = List.rev tokens.errors
let has_errors tokens = tokens.error_count <> 0

let omitted_diagnostics tokens =
  max 0 (tokens.error_count - tokens.max_diagnostics)

let[@zero_alloc] token tokens index =
  if index < 0 || index > tokens.count then
    invalid_arg "Lexer.token: invalid index";
  if index = tokens.count then
    #{
       kind = End;
       start = tokens.position;
       length = 0;
       line = tokens.line;
       column = tokens.column;
     }
  else
    #{
       kind = tokens.kinds.(index);
       start = tokens.starts.(index);
       length = tokens.lengths.(index);
       line = tokens.lines.(index);
       column = tokens.columns.(index);
     }

let text tokens index =
  let token = token tokens index in
  String.sub tokens.bytes token.#start token.#length

let[@zero_alloc] equal_range tokens start length word =
  length = String.length word
  && Source.equal_slice tokens.source ~start (Source.of_string word)
       ~other_start:0 ~length

let[@zero_alloc] matches tokens index word =
  let token = token tokens index in
  equal_range tokens token.#start token.#length word

let[@zero_alloc] is_trivia = function
  | Whitespace | Newline | Bom | Line_comment | Block_comment -> true
  | _ -> false

let kind_name = function
  | Name -> "name"
  | Keyword -> "keyword"
  | Decimal -> "decimal"
  | String -> "string"
  | Character -> "character"
  | Whitespace -> "whitespace"
  | Newline -> "newline"
  | Bom -> "bom"
  | Line_comment -> "line_comment"
  | Block_comment -> "block_comment"
  | Pragma -> "pragma"
  | Hole -> "hole"
  | Underscore -> "underscore"
  | Left_paren -> "left_paren"
  | Right_paren -> "right_paren"
  | Left_brace -> "left_brace"
  | Right_brace -> "right_brace"
  | Dot -> "dot"
  | Semicolon -> "semicolon"
  | At -> "at"
  | Colon -> "colon"
  | Equals -> "equals"
  | Arrow -> "arrow"
  | Lambda -> "lambda"
  | Forall -> "forall"
  | Bar -> "bar"
  | Invalid -> "invalid"
  | End -> "end"

let report tokens error start length =
  if tokens.error_count < tokens.max_diagnostics then
    tokens.errors <- { error; start; length } :: tokens.errors;
  tokens.error_count <- tokens.error_count + 1

let at_end tokens = tokens.position = String.length tokens.bytes

let starts_with tokens word =
  String.length word <= String.length tokens.bytes - tokens.position
  && equal_range tokens tokens.position (String.length word) word

let advance tokens =
  let decoded = Utf8.decode tokens.bytes ~offset:tokens.position in
  if decoded.#scalar < 0 then report tokens Invalid_utf8 tokens.position 1;
  let width =
    if
      decoded.#scalar = 13
      && tokens.position + 1 < String.length tokens.bytes
      && tokens.bytes.[tokens.position + 1] = '\n'
    then 2
    else decoded.#width
  in
  tokens.position <- tokens.position + width;
  if decoded.#scalar = 10 || decoded.#scalar = 13 then (
    tokens.line <- tokens.line + 1;
    tokens.column <- 1)
  else if decoded.#scalar = 9 then
    tokens.column <- tokens.column + (8 - ((tokens.column - 1) land 7))
  else tokens.column <- tokens.column + 1

let grow tokens =
  let capacity = Array.length tokens.kinds in
  if tokens.count = tokens.max_tokens then raise (Resource_exhausted Tokens);
  if tokens.count = capacity then (
    let added = min (max 8 (capacity / 2)) (tokens.max_tokens - capacity) in
    if added > Sys.max_array_length - capacity then
      raise (Resource_exhausted Tokens);
    let size = capacity + added in
    let extend array default =
      let output = Array.make size default in
      Array.blit array 0 output 0 capacity;
      output
    in
    tokens.kinds <- extend tokens.kinds Invalid;
    tokens.starts <- extend tokens.starts 0;
    tokens.lengths <- extend tokens.lengths 0;
    tokens.lines <- extend tokens.lines 0;
    tokens.columns <- extend tokens.columns 0)

let emit tokens kind start line column =
  grow tokens;
  let index = tokens.count in
  tokens.kinds.(index) <- kind;
  tokens.starts.(index) <- start;
  tokens.lengths.(index) <- tokens.position - start;
  tokens.lines.(index) <- line;
  tokens.columns.(index) <- column;
  tokens.count <- index + 1

let special = function
  | 0x2e | 0x3b | 0x7b | 0x7d | 0x28 | 0x29 | 0x40 | 0x22 -> true
  | _ -> false

let control scalar = (scalar < 32 && not (Utf8.is_space scalar)) || scalar = 127

let scan_nested tokens ~opening ~closing ~error start =
  if tokens.max_depth = 0 then raise (Resource_exhausted Nesting);
  let depth = ref 1 in
  for _ = 1 to String.length opening do
    advance tokens
  done;
  while !depth > 0 && not (at_end tokens) do
    if starts_with tokens opening then (
      if !depth = tokens.max_depth then raise (Resource_exhausted Nesting);
      incr depth;
      for _ = 1 to String.length opening do
        advance tokens
      done)
    else if starts_with tokens closing then (
      decr depth;
      for _ = 1 to String.length closing do
        advance tokens
      done)
    else advance tokens
  done;
  if !depth <> 0 then report tokens error start (tokens.position - start)

let scan_quoted tokens quote start =
  advance tokens;
  let closed = ref false in
  while (not !closed) && not (at_end tokens) do
    let byte = tokens.bytes.[tokens.position] in
    advance tokens;
    if byte = quote then closed := true
    else if byte = '\\' && not (at_end tokens) then advance tokens
  done;
  if not !closed then
    report tokens Unterminated_literal start (tokens.position - start)

let scan_while tokens predicate =
  let scanning = ref true in
  while !scanning && not (at_end tokens) do
    let decoded = Utf8.decode tokens.bytes ~offset:tokens.position in
    if predicate decoded.#scalar then advance tokens else scanning := false
  done

let keyword tokens start length =
  let same word = equal_range tokens start length word in
  match length with
  | 1 -> same "=" || same "|" || same ":" || same "?" || same "\\"
  | 2 -> same "->" || same "λ" || same ".." || same "do" || same "in"
  | 3 -> same "→" || same "∀" || same "..." || same "let"
  | 4 -> same "data" || same "open" || same "with"
  | 5 ->
      same "field" || same "infix" || same "macro" || same "quote"
      || same "using" || same "where"
  | 6 ->
      same "forall" || same "hiding" || same "import" || same "infixl"
      || same "infixr" || same "module" || same "mutual" || same "opaque"
      || same "public" || same "record" || same "syntax" || same "tactic"
  | 7 ->
      same "overlap" || same "pattern" || same "private" || same "rewrite"
      || same "unquote"
  | 8 ->
      same "abstract" || same "instance" || same "renaming" || same "variable"
  | 9 ->
      same "inductive" || same "postulate" || same "primitive"
      || same "quoteTerm" || same "unfolding"
  | 10 -> same "unquoteDef"
  | 11 ->
      same "coinductive" || same "constructor" || same "interleaved"
      || same "unquoteDecl"
  | 12 -> same "eta-equality"
  | 15 -> same "no-eta-equality"
  | _ -> false

let classify_word tokens start =
  let length = tokens.position - start in
  if equal_range tokens start length ":" then Colon
  else if equal_range tokens start length "=" then Equals
  else if
    equal_range tokens start length "->" || equal_range tokens start length "→"
  then Arrow
  else if
    equal_range tokens start length "\\" || equal_range tokens start length "λ"
  then Lambda
  else if
    equal_range tokens start length "forall"
    || equal_range tokens start length "∀"
  then Forall
  else if equal_range tokens start length "|" then Bar
  else if equal_range tokens start length "?" then Hole
  else if equal_range tokens start length "_" then Underscore
  else if keyword tokens start length then Keyword
  else
    let decimal = ref true in
    let valid_name = ref true in
    let part = ref start in
    for index = start to tokens.position - 1 do
      let byte = tokens.bytes.[index] in
      if byte < '0' || byte > '9' then decimal := false;
      if byte = '_' then (
        if index > start && !part = index then valid_name := false;
        if keyword tokens !part (index - !part) then valid_name := false;
        part := index + 1)
    done;
    if keyword tokens !part (tokens.position - !part) then valid_name := false;
    if !decimal then Decimal
    else if !valid_name then Name
    else (
      report tokens Invalid_name start length;
      Invalid)

let scan_one tokens =
  let start = tokens.position in
  let line = tokens.line in
  let column = tokens.column in
  let decoded = Utf8.decode tokens.bytes ~offset:start in
  let kind =
    if start = 0 && starts_with tokens "\xef\xbb\xbf" then (
      tokens.position <- 3;
      Bom)
    else if decoded.#scalar < 0 then (
      advance tokens;
      Invalid)
    else if decoded.#scalar = 10 || decoded.#scalar = 13 then (
      advance tokens;
      Newline)
    else if Utf8.is_space decoded.#scalar then (
      scan_while tokens (fun scalar ->
          scalar <> 10 && scalar <> 13 && Utf8.is_space scalar);
      Whitespace)
    else if control decoded.#scalar then (
      advance tokens;
      report tokens Control_character start (tokens.position - start);
      Invalid)
    else if starts_with tokens "--" then (
      while
        (not (at_end tokens))
        && tokens.bytes.[tokens.position] <> '\n'
        && tokens.bytes.[tokens.position] <> '\r'
      do
        advance tokens
      done;
      Line_comment)
    else if starts_with tokens "{-" then (
      let pragma = starts_with tokens "{-#" in
      scan_nested tokens ~opening:"{-" ~closing:"-}" ~error:Unterminated_comment
        start;
      if pragma then Pragma else Block_comment)
    else if starts_with tokens "{!" then (
      scan_nested tokens ~opening:"{!" ~closing:"!}" ~error:Unterminated_hole
        start;
      Hole)
    else
      match tokens.bytes.[start] with
      | '(' ->
          advance tokens;
          Left_paren
      | ')' ->
          advance tokens;
          Right_paren
      | '{' ->
          advance tokens;
          Left_brace
      | '}' ->
          advance tokens;
          Right_brace
      | '.' ->
          advance tokens;
          Dot
      | ';' ->
          advance tokens;
          Semicolon
      | '@' ->
          advance tokens;
          At
      | '"' ->
          scan_quoted tokens '"' start;
          String
      | '\'' ->
          scan_quoted tokens '\'' start;
          Character
      | _ ->
          scan_while tokens (fun scalar ->
              scalar >= 0
              && (not (control scalar))
              && (not (Utf8.is_space scalar))
              && not (special scalar));
          classify_word tokens start
  in
  emit tokens kind start line column

let scan ?(max_bytes = 16 * 1024 * 1024) ?(max_tokens = 1_000_000)
    ?(max_depth = 256) ?(max_diagnostics = 64) source =
  if max_bytes < 0 || max_tokens < 0 || max_depth < 0 || max_diagnostics < 0
  then invalid_arg "Lexer.scan: negative limit";
  if Source.length source > max_bytes then
    raise (Resource_exhausted Source_bytes);
  let tokens =
    {
      source;
      bytes = Source.text source;
      max_tokens;
      max_depth;
      max_diagnostics;
      kinds = [||];
      starts = [||];
      lengths = [||];
      lines = [||];
      columns = [||];
      count = 0;
      position = 0;
      line = 1;
      column = 1;
      errors = [];
      error_count = 0;
    }
  in
  while not (at_end tokens) do
    scan_one tokens
  done;
  tokens

let tree store tokens =
  let children =
    Array.init tokens.count (fun index ->
        let token = token tokens index in
        let kind =
          match token.#kind with
          | Whitespace | Newline | Bom -> Tree.Space
          | Line_comment | Block_comment | Pragma -> Tree.Comment
          | Invalid -> Tree.Error
          | _ -> Tree.Text
        in
        Tree.token store kind tokens.source ~start:token.#start
          ~length:token.#length)
  in
  Tree.node store Tree.Root children
