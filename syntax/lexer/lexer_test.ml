open Test_support

let scan text = Lexer.scan (Source.of_string text)

let significant tokens =
  List.init (Lexer.count tokens) Fun.id
  |> List.filter (fun index ->
         not (Lexer.is_trivia (Lexer.token tokens index).#kind))
  |> List.map (fun index -> Lexer.text tokens index)

let preserves_every_byte text =
  let tokens = scan text in
  let position = ref 0 in
  for index = 0 to Lexer.count tokens - 1 do
    let token = Lexer.token tokens index in
    equal_int ~expected:!position token.#start;
    require (token.#length > 0) "a concrete token made no progress";
    position := !position + token.#length
  done;
  equal_int ~expected:(String.length text) !position;
  let store = Tree.create_store ~capacity:0 in
  equal_string ~expected:text (Tree.to_string (Lexer.tree store tokens))

let arbitrary_bytes_partition_without_loss () =
  for byte = 0 to 255 do
    preserves_every_byte (String.make 1 (Char.chr byte))
  done;
  let random = Random.State.make [| 0x616778 |] in
  for _ = 1 to 2000 do
    preserves_every_byte
      (String.init (Random.State.int random 128) (fun _ ->
           Char.chr (Random.State.int random 256)))
  done

let agda_names_are_maximal_and_keywords_require_boundaries () =
  let tokens =
    scan "module M where\nx=y : Set\nf→g = λx → x\n_+_ data? :: 0b foo__bar _→_"
  in
  require
    (significant tokens
    = [
        "module";
        "M";
        "where";
        "x=y";
        ":";
        "Set";
        "f→g";
        "=";
        "λx";
        "→";
        "x";
        "_+_";
        "data?";
        "::";
        "0b";
        "foo__bar";
        "_→_";
      ])
    "a keyword inside a name split the token";
  equal_int ~expected:2 (List.length (Lexer.diagnostics tokens))

let nested_comments_pragmas_and_holes_remain_distinct () =
  let text =
    "{-# OPTIONS --safe #-}\n{- a {- b -} c -} x -- λ\n{! f {!x!} !}"
  in
  let tokens = scan text in
  require (not (Lexer.has_errors tokens)) "well-formed nesting was rejected";
  require
    (significant tokens = [ "{-# OPTIONS --safe #-}"; "x"; "{! f {!x!} !}" ])
    "pragma or hole became trivia";
  preserves_every_byte text

let quotes_do_not_start_comments () =
  let tokens = scan "\"{- not a comment -} \\\"\" '\\n' 'λ'" in
  require (not (Lexer.has_errors tokens)) "escaped quote did not close";
  require
    (significant tokens = [ "\"{- not a comment -} \\\"\""; "'\\n'"; "'λ'" ])
    "quoted content changed"

let positions_handle_bom_crlf_tabs_and_unicode () =
  let tokens = scan "\xef\xbb\xbfλ\r\n\tx\n" in
  let x = Lexer.token tokens 4 in
  equal_string ~expected:"x" (Lexer.text tokens 4);
  equal_int ~expected:2 x.#line;
  equal_int ~expected:9 x.#column;
  let eof = Lexer.token tokens (Lexer.count tokens) in
  equal_int ~expected:3 eof.#line;
  equal_int ~expected:1 eof.#column;
  equal_int ~expected:0 eof.#length

let malformed_input_is_retained_and_never_silently_clean () =
  List.iter
    (fun text ->
      let tokens = scan text in
      require (Lexer.has_errors tokens) "malformed input had no error";
      preserves_every_byte text)
    [
      "\xff";
      "-- \xff";
      "{- \xc0\x80 -}";
      "\000";
      "{-";
      "{!";
      "\"";
      "'";
      "foo__bar";
    ];
  let tokens = Lexer.scan ~max_diagnostics:0 (Source.of_string "\xff\xfe") in
  require (Lexer.has_errors tokens) "a zero diagnostic budget hid failure";
  equal_int ~expected:0 (List.length (Lexer.diagnostics tokens));
  equal_int ~expected:2 (Lexer.omitted_diagnostics tokens)

let resource_limits_fail_distinctly () =
  let exhausted expected exercise =
    raises ~expected:"lexer resource exhaustion"
      ~matches:(function
        | Lexer.Resource_exhausted actual -> actual = expected | _ -> false)
      exercise
  in
  exhausted Lexer.Source_bytes (fun () ->
      ignore (Lexer.scan ~max_bytes:0 (Source.of_string "x")));
  exhausted Lexer.Tokens (fun () ->
      ignore (Lexer.scan ~max_tokens:0 (Source.of_string "x")));
  exhausted Lexer.Nesting (fun () ->
      ignore (Lexer.scan ~max_depth:1 (Source.of_string "{- {- -} -}")));
  List.iter
    (fun index ->
      invalid_argument (fun () ->
          let _ = Lexer.token (scan "x") index in
          ()))
    [ -1; 2; max_int ];
  invalid_argument (fun () ->
      ignore (Lexer.scan ~max_tokens:(-1) (Source.of_string "")))

let scanning_long_runs_does_not_allocate_per_byte () =
  List.iter
    (fun bytes ->
      let source = Source.of_string bytes in
      Gc.full_major ();
      let before = Gc.allocated_bytes () in
      let tokens = Lexer.scan source in
      let allocated = Gc.allocated_bytes () -. before in
      equal_int ~expected:1 (Lexer.count tokens);
      if allocated > 4096. then
        failf "one long token allocated %.0f bytes" allocated)
    [ String.make (1024 * 1024) 'x'; String.make (1024 * 1024) '_' ]

let () =
  run "lexer"
    [
      case "arbitrary bytes partition and reconstruct exactly"
        arbitrary_bytes_partition_without_loss;
      case "names are maximal and keywords require boundaries"
        agda_names_are_maximal_and_keywords_require_boundaries;
      case "comments, pragmas, and holes retain distinct roles"
        nested_comments_pragmas_and_holes_remain_distinct;
      case "quoted text does not start comments" quotes_do_not_start_comments;
      case "positions handle BOM, CRLF, tabs, and Unicode"
        positions_handle_bom_crlf_tabs_and_unicode;
      case "malformed input is retained and diagnosed"
        malformed_input_is_retained_and_never_silently_clean;
      case "resource limits fail distinctly" resource_limits_fail_distinctly;
      case "long runs do not allocate per byte"
        scanning_long_runs_does_not_allocate_per_byte;
    ]
