open Test_support

let rejects text =
  raises ~expected:("invalid JSON: " ^ text)
    ~matches:(function Json.Error _ -> true | _ -> false)
    (fun () -> ignore (Json.parse text))

let resource action =
  raises ~expected:"JSON resource exhaustion"
    ~matches:(function Json.Resource_exhausted -> true | _ -> false)
    action

let scalars_and_number_lexemes_round_trip () =
  List.iter
    (fun text -> equal_string ~expected:text (Json.render (Json.parse text)))
    [
      "null";
      "true";
      "false";
      "0";
      "-0";
      "1.25e+300";
      "123456789012345678901234567890";
      "[]";
      "{}";
      "[null,true,{},[1,-2]]";
    ];
  equal_string ~expected:"[1,2]" (Json.render (Json.parse " \r\n [ 1, 2 ]\t"));
  equal_int ~expected:min_int (Option.get (Json.integer (Json.int min_int)));
  equal_int ~expected:max_int (Option.get (Json.integer (Json.int max_int)));
  List.iter
    (fun text ->
      if Json.integer (Json.parse text) <> None then failf "rounded %s" text)
    [ "1.0"; "1e0"; "123456789012345678901234567890" ]

let string_decoding_handles_unicode_and_all_controls () =
  let text = "a\000\b\012\n\r\t\"\\/λ😀" in
  equal_string
    ~expected:(Json.render (Json.string text))
    (Json.render
       (Json.parse "\"a\\u0000\\b\\f\\n\\r\\t\\\"\\\\\\/λ\\uD83D\\uDE00\""));
  for scalar = 0 to 255 do
    let text =
      if scalar < 128 then String.make 1 (Char.chr scalar)
      else "λ" ^ string_of_int scalar
    in
    match Json.parse (Json.render (Json.string text)) with
    | Json.String actual -> equal_string ~expected:text actual
    | _ -> failf "lost string value"
  done;
  List.iter rejects
    [
      "\"\\uD800\"";
      "\"\\uDC00\"";
      "\"\\uD800\\u0041\"";
      "\"\\u12xz\"";
      "\"\\x00\"";
      "\"\xff\"";
      "\"\xed\xa0\x80\"";
      "\"\n\"";
      "\"\\";
      "\"unterminated";
    ];
  raises ~expected:"invalid UTF-8 output"
    ~matches:(function Json.Error _ -> true | _ -> false)
    (fun () -> ignore (Json.render (Json.string "\xff")))

let invalid_grammar_never_becomes_a_value () =
  List.iter rejects
    [
      "";
      "nul";
      "True";
      "+1";
      "01";
      "-01";
      "1.";
      ".1";
      "1e";
      "1e+";
      "NaN";
      "[1,]";
      "{\"x\":1,}";
      "{x:1}";
      "[";
      "{";
      "null false";
      "[1 2]";
      "{\"x\" 1}";
      "\239\187\191null";
      "\000";
    ];
  List.iter rejects [ "null\000"; "[\000]"; "\011null"; "\012null" ]

let duplicate_decoded_names_are_explicit () =
  let value = Json.parse "{\"x\":1,\"\\u0078\":2,\"other\":3}" in
  raises ~expected:"duplicate decoded member"
    ~matches:(function Json.Duplicate_member "x" -> true | _ -> false)
    (fun () -> ignore (Json.member value "x"));
  equal_int ~expected:3
    (Option.get (Json.integer (Option.get (Json.member value "other"))));
  if Json.member value "missing" <> None then failf "invented member";
  resource (fun () -> ignore (Json.member ~max_fields:2 value "other"))

let parsing_and_output_obey_independent_budgets () =
  resource (fun () -> ignore (Json.parse ~max_bytes:3 "null"));
  resource (fun () -> ignore (Json.parse ~max_nodes:0 "null"));
  resource (fun () -> ignore (Json.parse ~max_nodes:2 "{\"x\":1}"));
  resource (fun () -> ignore (Json.parse ~max_depth:2 "[[[0]]]"));
  ignore (Json.parse ~max_bytes:4 ~max_nodes:1 ~max_depth:0 "null");
  let nested = Json.parse "[[[0]]]" in
  resource (fun () -> ignore (Json.render ~max_depth:2 nested));
  resource (fun () -> ignore (Json.render ~max_nodes:2 nested));
  resource (fun () -> ignore (Json.render ~max_bytes:3 Json.null));
  resource (fun () -> ignore (Json.render ~max_bytes:7 (Json.string "\000")));
  equal_string ~expected:"\"\\u0000\""
    (Json.render ~max_bytes:8 (Json.string "\000"));
  invalid_argument (fun () -> ignore (Json.parse ~max_nodes:(-1) "null"))

let every_string_prefix_is_checked_without_out_of_bounds_reads () =
  List.iter
    (fun text ->
      for length = 0 to String.length text - 1 do
        rejects (String.sub text 0 length)
      done)
    [ "\"λ😀\""; "\"\\uD83D\\uDE00\""; "{\"x\":[true,false,null]}" ];
  let random = Random.State.make [| 0x8259 |] in
  for _ = 1 to 5000 do
    let text =
      String.init (Random.State.int random 64) (fun _ ->
          Char.chr (Random.State.int random 256))
    in
    try
      let value = Json.parse text in
      let canonical = Json.render value in
      equal_string ~expected:canonical (Json.render (Json.parse canonical))
    with Json.Error _ -> ()
  done

let () =
  run "json"
    [
      case "scalars and number lexemes round-trip"
        scalars_and_number_lexemes_round_trip;
      case "strings decode Unicode and every control"
        string_decoding_handles_unicode_and_all_controls;
      case "invalid grammar never becomes a value"
        invalid_grammar_never_becomes_a_value;
      case "duplicate decoded member names are explicit"
        duplicate_decoded_names_are_explicit;
      case "parsing and output have independent budgets"
        parsing_and_output_obey_independent_budgets;
      case "prefixes and arbitrary bytes never escape the parser"
        every_string_prefix_is_checked_without_out_of_bounds_reads;
    ]
