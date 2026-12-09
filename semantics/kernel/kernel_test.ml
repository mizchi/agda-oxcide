open Test_support
open Kernel

let identity_type visibility universe =
  Pi (visibility, Sort universe, Pi (Explicit, Var 0, Var 1))

let identity visibility = Lam (visibility, Lam (Explicit, Var 0))

let rejects expected exercise =
  raises ~expected:"kernel rejection"
    ~matches:(function Error actual -> actual = expected | _ -> false)
    exercise

let explicit_and_implicit_dependent_identity_check () =
  List.iter
    (fun visibility ->
      let kernel = create () in
      check kernel ~type_:(identity_type visibility 0) (identity visibility);
      equal_int ~expected:0 (globals kernel))
    [ Explicit; Implicit ]

let universe_hierarchy_cannot_collapse () =
  let kernel = create () in
  require (infer kernel (Sort 0) = Sort 1) "Set did not inhabit Set1";
  check kernel ~type_:(Sort 1) (Sort 0);
  rejects Type_mismatch (fun () -> check kernel ~type_:(Sort 0) (Sort 0));
  rejects Type_mismatch (fun () -> check kernel ~type_:(Sort 2) (Sort 0));
  List.iter
    (fun level ->
      rejects Invalid_universe (fun () -> ignore (infer kernel (Sort level))))
    [ -1; 1024; max_int ]

let dependent_results_use_the_bound_type () =
  let kernel = create () in
  rejects Type_mismatch (fun () ->
      check kernel ~type_:(identity_type Explicit 0)
        (Lam (Explicit, Lam (Explicit, Sort 0))));
  rejects (Unbound_variable 0) (fun () -> ignore (infer kernel (Var 0)))

let beta_conversion_checks_types_without_text_round_trips () =
  let kernel = create () in
  let family =
    define kernel
      ~type_:(Pi (Explicit, Sort 1, Sort 1))
      ~body:(Lam (Explicit, Var 0))
  in
  let beta_type = App (Explicit, Global family, Sort 0) in
  let function_type = Pi (Explicit, beta_type, Sort 0) in
  let body = Lam (Explicit, Var 0) in
  check kernel ~type_:function_type body;
  require
    (normalize kernel ~type_:function_type body = body)
    "normalization changed identity"

let application_instantiates_dependent_codomain () =
  let kernel = create () in
  let id =
    define kernel ~type_:(identity_type Explicit 1) ~body:(identity Explicit)
  in
  let applied = App (Explicit, Global id, Sort 0) in
  let expected = Pi (Explicit, Sort 0, Sort 0) in
  require
    (infer kernel applied = expected)
    "application lost the dependent substitution";
  require
    (normalize kernel ~type_:expected applied = Lam (Explicit, Var 0))
    "beta reduction failed"

let unchecked_or_recursive_globals_never_publish () =
  let kernel = create () in
  rejects (Unknown_global 0) (fun () ->
      ignore (define kernel ~type_:(Sort 1) ~body:(Global 0)));
  equal_int ~expected:0 (globals kernel);
  rejects Type_mismatch (fun () ->
      ignore (define kernel ~type_:(Sort 0) ~body:(Sort 0)));
  equal_int ~expected:0 (globals kernel);
  let id =
    define kernel ~type_:(identity_type Explicit 0) ~body:(identity Explicit)
  in
  equal_int ~expected:0 id;
  equal_int ~expected:1 (globals kernel);
  require
    (global_type kernel id = identity_type Explicit 0)
    "global type changed";
  require (definition kernel id = identity Explicit) "published body changed"

let visibility_is_part_of_typing () =
  let kernel = create () in
  rejects Visibility_mismatch (fun () ->
      check kernel ~type_:(identity_type Implicit 0) (identity Explicit));
  let id =
    define kernel ~type_:(identity_type Implicit 1) ~body:(identity Implicit)
  in
  rejects Visibility_mismatch (fun () ->
      ignore (infer kernel (App (Explicit, Global id, Sort 0))))

let resource_refusal_never_publishes_a_definition () =
  let exhausted expected exercise =
    raises ~expected:"kernel resource exhaustion"
      ~matches:(function
        | Resource_exhausted actual -> actual = expected | _ -> false)
      exercise
  in
  let kernel = create ~max_steps:0 () in
  exhausted Steps (fun () ->
      ignore (define kernel ~type_:(Sort 1) ~body:(Sort 0)));
  equal_int ~expected:0 (globals kernel);
  let kernel = create ~max_depth:1 () in
  exhausted Depth (fun () ->
      check kernel ~type_:(identity_type Explicit 0) (identity Explicit));
  let kernel = create ~max_globals:0 () in
  exhausted Globals (fun () ->
      ignore (define kernel ~type_:(Sort 1) ~body:(Sort 0)));
  invalid_argument (fun () -> ignore (create ~max_steps:(-1) ()))

let expected_type_cursors_share_checked_semantics () =
  let kernel = create () in
  let root = prepare kernel (identity_type Implicit 0) in
  require (visibility root = Some Implicit) "implicit head was lost";
  let opened = enter root in
  require (visibility opened = Some Explicit) "dependent codomain did not open";
  invalid_argument (fun () ->
      ignore (define_prepared opened ~body:(identity Explicit)));
  equal_int ~expected:0 (globals kernel);
  ignore (define_prepared root ~body:(identity Implicit));
  equal_int ~expected:1 (globals kernel)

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
  raises ~expected:"shared kernel fuel exhaustion"
    ~matches:(function Resource_exhausted Steps -> true | _ -> false)
    (fun () ->
      for _ = 1 to 100 do
        ignore (accepts expected (Var 0))
      done)

let () =
  run "kernel"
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
