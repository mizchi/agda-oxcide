open Test_support

let check text = Check.run (Source.of_string text)

let owned_identity_fixture_checks_in_process () =
  let source =
    In_channel.with_open_bin "../../tests/_fixtures/owned/identity.agda"
      In_channel.input_all
  in
  match check source with
  | Ok result -> equal_int ~expected:2 (Check.declarations result)
  | Error error -> fail error.message

let diagnostics_keep_exact_byte_origins () =
  (match check "-- λ\r\n\t\xff" with
  | Error diagnostic ->
      require (diagnostic.kind = Check.Lexical) "wrong diagnostic category";
      equal_int ~expected:2 diagnostic.line;
      equal_int ~expected:9 diagnostic.column;
      equal_int ~expected:8 diagnostic.start
  | Ok _ -> fail "invalid UTF-8 checked");
  match check "bad : Set\nbad = Set" with
  | Error diagnostic ->
      require (diagnostic.kind = Check.Typing) "wrong typing category";
      equal_string ~expected:"type mismatch" diagnostic.message
  | Ok _ -> fail "type-in-type was accepted"

let syntax_goals_and_resource_failures_are_not_success () =
  List.iter
    (fun text ->
      require (Result.is_error (check text)) "invalid source checked")
    [ "postulate A : Set"; "x : Set\nx = ?"; "x : Set\nx = x" ];
  match Check.run ~max_steps:0 (Source.of_string "U : Set₁\nU = Set") with
  | Error diagnostic ->
      require (diagnostic.kind = Check.Resource) "budget became a type error"
  | Ok _ -> fail "an exhausted check succeeded"

let suppressed_lexical_messages_do_not_become_clean () =
  let tokens = Lexer.scan ~max_diagnostics:0 (Source.of_string "\xff") in
  match Check.lexical_diagnostic tokens with
  | Some diagnostic ->
      require
        (diagnostic.kind = Check.Lexical)
        "suppressed failure changed category"
  | None -> fail "suppressed lexical errors became clean"

let () =
  run "check"
    [
      case "the owned identity fixture checks in process"
        owned_identity_fixture_checks_in_process;
      case "diagnostics retain byte origins" diagnostics_keep_exact_byte_origins;
      case "syntax, goals, and budgets never become success"
        syntax_goals_and_resource_failures_are_not_success;
      case "suppressed lexical messages do not become clean"
        suppressed_lexical_messages_do_not_become_clean;
    ]
