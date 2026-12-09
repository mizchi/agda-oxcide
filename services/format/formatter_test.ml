open Test_support

let scan text = Lexer.scan (Source.of_string text)
let format text = Formatter.render (scan text)

let rules_are_idempotent_and_preserve_layout () =
  List.iter
    (fun (source, expected) ->
      let actual = format source in
      equal_string ~expected actual;
      equal_string ~expected:actual (format actual))
    [
      ("", "");
      ("  ", "");
      ("x  \n", "x\n");
      ("\tx\t\r\n", "\tx\r\n");
      ("x", "x\n");
      ("x\n \t", "x\n");
      ("x\xc2\xa0  ", "x\xc2\xa0\n");
    ]

let comments_literals_and_goals_are_opaque () =
  List.iter
    (fun text -> equal_string ~expected:(text ^ "\n") (format text))
    [
      "-- comment  "; "{- block  -}"; "\"literal  \ninside  \""; "{! x  \n y !}";
    ]

let checked_programs_remain_checked () =
  let source = "id : {A : Set} → A → A  \nid x = x  " in
  let check text =
    text |> scan |> Surface.parse |> Elaborator.check |> Elaborator.declarations
  in
  equal_int ~expected:(check source) (check (format source))

let clean_input_reuses_its_string_and_edits_are_bounded () =
  let source = "name\n" in
  same source (format source);
  raises ~expected:"edit budget exhaustion"
    ~matches:(function Formatter.Resource_exhausted -> true | _ -> false)
    (fun () -> ignore (Formatter.plan ~max_edits:0 (scan "x ")));
  raises ~expected:"invalid source"
    ~matches:(function Formatter.Invalid_source -> true | _ -> false)
    (fun () -> ignore (format "\xff"))

let () =
  run "formatter"
    [
      case "rules are idempotent and preserve layout"
        rules_are_idempotent_and_preserve_layout;
      case "comments, literals, and goals are opaque"
        comments_literals_and_goals_are_opaque;
      case "checked programs remain checked" checked_programs_remain_checked;
      case "clean strings are reused and edits are bounded"
        clean_input_reuses_its_string_and_edits_are_bounded;
    ]
