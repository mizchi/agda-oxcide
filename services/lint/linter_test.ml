open Test_support

let inspect ?max_diagnostics text =
  text |> Source.of_string |> Lexer.scan |> Linter.inspect ?max_diagnostics

let diagnostics_and_fixes_share_token_origins () =
  let report = inspect "λ  \r\n?" in
  equal_int ~expected:3 report.total;
  match report.diagnostics with
  | [ trailing; goal; newline ] ->
      require
        (trailing.code = Linter.Trailing_whitespace)
        "trailing space diagnostic changed";
      equal_int ~expected:2 trailing.column;
      require (Option.is_some trailing.fix) "format fix missing";
      require
        (goal.code = Linter.Visible_goal && goal.fix = None)
        "goal became an automatic proof";
      equal_int ~expected:2 goal.line;
      require
        (newline.code = Linter.Missing_final_newline)
        "EOF diagnostic changed"
  | _ -> fail "expected ordered trailing, goal, and newline diagnostics"

let truncation_never_turns_dirty_input_clean () =
  let report = inspect ~max_diagnostics:0 "x " in
  equal_int ~expected:0 (List.length report.diagnostics);
  equal_int ~expected:2 report.total;
  equal_int ~expected:2 report.omitted;
  require (not (Linter.clean report)) "truncated diagnostics became clean"

let opaque_content_does_not_create_false_goals () =
  require
    (Linter.clean (inspect "\"?\"\n-- ?\n{- ? -}\n"))
    "opaque question mark became a goal";
  let tokens = Lexer.scan (Source.of_string "x  ") in
  require
    (Linter.clean (inspect (Formatter.render tokens)))
    "format fixes left style diagnostics"

let () =
  run "linter"
    [
      case "diagnostics and fixes share token origins"
        diagnostics_and_fixes_share_token_origins;
      case "truncation never makes dirty input clean"
        truncation_never_turns_dirty_input_clean;
      case "opaque tokens do not create false goals"
        opaque_content_does_not_create_false_goals;
    ]
