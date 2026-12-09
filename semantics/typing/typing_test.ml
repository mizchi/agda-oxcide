open Test_support
open Typing

let identity_type visibility universe =
  Pi (visibility, Sort universe, Pi (Explicit, Var 0, Var 1))

let identity visibility = Lam (visibility, Lam (Explicit, Var 0))

let rejects expected exercise =
  raises ~expected:"typing rejection"
    ~matches:(function Error actual -> actual = expected | _ -> false)
    exercise

let explicit_and_implicit_dependent_identity_check () =
  List.iter
    (fun visibility ->
      let typing = create () in
      check typing ~type_:(identity_type visibility 0) (identity visibility);
      equal_int ~expected:0 (globals typing))
    [ Explicit; Implicit ]

let universe_hierarchy_cannot_collapse () =
  let typing = create () in
  require (infer typing (Sort 0) = Sort 1) "Set did not inhabit Set1";
  check typing ~type_:(Sort 1) (Sort 0);
  rejects Type_mismatch (fun () -> check typing ~type_:(Sort 0) (Sort 0));
  rejects Type_mismatch (fun () -> check typing ~type_:(Sort 2) (Sort 0));
  List.iter
    (fun level ->
      rejects Invalid_universe (fun () -> ignore (infer typing (Sort level))))
    [ -1; 1024; max_int ]

let dependent_results_use_the_bound_type () =
  let typing = create () in
  rejects Type_mismatch (fun () ->
      check typing ~type_:(identity_type Explicit 0)
        (Lam (Explicit, Lam (Explicit, Sort 0))));
  rejects (Unbound_variable 0) (fun () -> ignore (infer typing (Var 0)))

let beta_conversion_checks_types_without_text_round_trips () =
  let typing = create () in
  let family =
    define typing
      ~type_:(Pi (Explicit, Sort 1, Sort 1))
      ~body:(Lam (Explicit, Var 0))
  in
  let beta_type = App (Explicit, Global family, Sort 0) in
  let function_type = Pi (Explicit, beta_type, Sort 0) in
  let body = Lam (Explicit, Var 0) in
  check typing ~type_:function_type body;
  require
    (normalize typing ~type_:function_type body = body)
    "normalization changed identity"

let application_instantiates_dependent_codomain () =
  let typing = create () in
  let id =
    define typing ~type_:(identity_type Explicit 1) ~body:(identity Explicit)
  in
  let applied = App (Explicit, Global id, Sort 0) in
  let expected = Pi (Explicit, Sort 0, Sort 0) in
  require
    (infer typing applied = expected)
    "application lost the dependent substitution";
  require
    (normalize typing ~type_:expected applied = Lam (Explicit, Var 0))
    "beta reduction failed"

let unchecked_or_recursive_globals_never_publish () =
  let typing = create () in
  rejects (Unknown_global 0) (fun () ->
      ignore (define typing ~type_:(Sort 1) ~body:(Global 0)));
  equal_int ~expected:0 (globals typing);
  rejects Type_mismatch (fun () ->
      ignore (define typing ~type_:(Sort 0) ~body:(Sort 0)));
  equal_int ~expected:0 (globals typing);
  let id =
    define typing ~type_:(identity_type Explicit 0) ~body:(identity Explicit)
  in
  equal_int ~expected:0 id;
  equal_int ~expected:1 (globals typing);
  require
    (global_type typing id = identity_type Explicit 0)
    "global type changed";
  require (definition typing id = identity Explicit) "published body changed"

let visibility_is_part_of_typing () =
  let typing = create () in
  rejects Visibility_mismatch (fun () ->
      check typing ~type_:(identity_type Implicit 0) (identity Explicit));
  let id =
    define typing ~type_:(identity_type Implicit 1) ~body:(identity Implicit)
  in
  rejects Visibility_mismatch (fun () ->
      ignore (infer typing (App (Explicit, Global id, Sort 0))))

let resource_refusal_never_publishes_a_definition () =
  let exhausted expected exercise =
    raises ~expected:"typing resource exhaustion"
      ~matches:(function
        | Resource_exhausted actual -> actual = expected | _ -> false)
      exercise
  in
  let typing = create ~max_steps:0 () in
  exhausted Steps (fun () ->
      ignore (define typing ~type_:(Sort 1) ~body:(Sort 0)));
  equal_int ~expected:0 (globals typing);
  let typing = create ~max_depth:1 () in
  exhausted Depth (fun () ->
      check typing ~type_:(identity_type Explicit 0) (identity Explicit));
  let typing = create ~max_globals:0 () in
  exhausted Globals (fun () ->
      ignore (define typing ~type_:(Sort 1) ~body:(Sort 0)));
  invalid_argument (fun () -> ignore (create ~max_steps:(-1) ()))

let expected_type_cursors_share_checked_semantics () =
  let typing = create () in
  let root = prepare typing (identity_type Implicit 0) in
  require (visibility root = Some Implicit) "implicit head was lost";
  let opened = enter root in
  require (visibility opened = Some Explicit) "dependent codomain did not open";
  invalid_argument (fun () ->
      ignore (define_prepared opened ~body:(identity Explicit)));
  equal_int ~expected:0 (globals typing);
  ignore (define_prepared root ~body:(identity Implicit));
  equal_int ~expected:1 (globals typing)

let open_candidates_use_the_typed_context_and_shared_budget () =
  let expected =
    prepare (create ()) (identity_type Explicit 0) |> enter |> enter
  in
  equal_int ~expected:2 (locals expected);
  require (accepts expected (Var 0)) "the local inhabitant was refused";
  require
    (not (accepts expected (Var 1)))
    "a type was mistaken for its inhabitant";
  let expected = prepare (create ~max_steps:8 ()) (Sort 0) in
  raises ~expected:"shared typing fuel exhaustion"
    ~matches:(function Resource_exhausted Steps -> true | _ -> false)
    (fun () ->
      for _ = 1 to 100 do
        ignore (accepts expected (Var 0))
      done)

let () =
  run "typing"
    [
      case "explicit and implicit dependent identity check"
        explicit_and_implicit_dependent_identity_check;
      case "universes neither collapse nor become cumulative"
        universe_hierarchy_cannot_collapse;
      case "dependent results use the bound type"
        dependent_results_use_the_bound_type;
      case "conversion beta-reduces types in memory"
        beta_conversion_checks_types_without_text_round_trips;
      case "application instantiates dependent codomains"
        application_instantiates_dependent_codomain;
      case "unchecked and recursive globals never publish"
        unchecked_or_recursive_globals_never_publish;
      case "visibility is part of typing" visibility_is_part_of_typing;
      case "resource refusal never publishes a definition"
        resource_refusal_never_publishes_a_definition;
      case "expected-type cursors share checked semantics"
        expected_type_cursors_share_checked_semantics;
      case "open candidates use typed context and shared fuel"
        open_candidates_use_the_typed_context_and_shared_budget;
    ]
