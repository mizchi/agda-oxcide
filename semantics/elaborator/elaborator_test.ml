open Test_support

let check text =
  text |> Source.of_string |> Lexer.scan |> Surface.parse |> Elaborator.check

let rejected text =
  raises ~expected:"elaboration rejection"
    ~matches:(function Elaborator.Error _ -> true | _ -> false)
    (fun () -> ignore (check text))

let explicit_and_implicit_identity_use_the_same_kernel () =
  let checked =
    check
      "module identity where\n\
       identity : {A : Set} → A → A\n\
       identity value = value\n\
       dependent-identity : (A : Set) → A → A\n\
       dependent-identity A value = value\n"
  in
  equal_int ~expected:2 (Elaborator.declarations checked)

let definitions_can_reference_checked_globals () =
  let checked =
    check
      "id : (A : Set) → A → A\n\
       id A x = x\n\
       copy : (A : Set) → A → A\n\
       copy = id\n"
  in
  equal_int ~expected:2 (Elaborator.declarations checked)

let named_implicit_parameters_bind_the_source_name () =
  let checked = check "id : {A : Set} → A → A\nid {A} = λ x → x\n" in
  equal_int ~expected:1 (Elaborator.declarations checked)

let failures_are_not_checked_modules () =
  List.iter rejected
    [
      "bad : Set\nbad = Set";
      "bad : Set₁\nbad = ?";
      "bad : Set₁\nbad = bad";
      "bad : Set₁\nbad = missing";
      "id : (A : Set) → A → A\nid A x = A";
      "U : Set₁\nU = Set\nU : Set₁\nU = Set";
    ]

let () =
  run "elaborator"
    [
      case "explicit and implicit identity use one kernel"
        explicit_and_implicit_identity_use_the_same_kernel;
      case "definitions reference only checked globals"
        definitions_can_reference_checked_globals;
      case "named hidden parameters bind source names"
        named_implicit_parameters_bind_the_source_name;
      case "goals, bad types, recursion, and unknown names fail"
        failures_are_not_checked_modules;
    ]
