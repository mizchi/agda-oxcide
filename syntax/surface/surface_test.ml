open Test_support

let parse text = Surface.parse (Lexer.scan (Source.of_string text))

let rejected text =
  raises ~expected:"surface diagnostic"
    ~matches:(function Surface.Error _ -> true | _ -> false)
    (fun () -> ignore (parse text))

let identity_views_keep_the_original_syntax () =
  let text =
    "{-# OPTIONS --safe --without-K #-}\n\
     module identity where\n\n\
     identity : {A : Set} → A → A\n\
     identity value = value\n"
  in
  let file = parse text in
  let tree = Surface.tree file in
  equal_string ~expected:text (Tree.to_string tree);
  same tree (Surface.tree file);
  equal_int ~expected:1 (List.length (Surface.declarations file));
  match Surface.declarations file with
  | [ declaration ] -> (
      equal_string ~expected:"identity"
        (Lexer.text (Surface.tokens file) declaration.name);
      equal_int ~expected:1 (List.length declaration.parameters);
      match declaration.signature.form with
      | Surface.Function (binder, _, _) ->
          require
            (binder.visibility = Surface.Implicit)
            "implicit binder was lost"
      | _ -> fail "expected an implicit dependent function")
  | _ -> fail "expected one declaration"

let dependent_and_lambda_forms_preserve_roles () =
  let file = parse "id : (A : Set) → A → A\nid A x = (λ y → y) x\n" in
  let declaration = List.hd (Surface.declarations file) in
  equal_int ~expected:2 (List.length declaration.parameters);
  (match declaration.body.form with
  | Surface.Application (Surface.Explicit, _, _) -> ()
  | _ -> fail "application role was lost");
  require
    (declaration.body.tokens == Surface.tokens file)
    "view lost its source owner"

let declaration_layout_and_signatures_are_required () =
  List.iter rejected
    [
      "x : Set\ny = x";
      "x = Set";
      "x : Set\nx =";
      "x : (Set\nx = Set";
      "x : Set ->\nSet\nx = Set";
      "module";
      "module where";
      "module M.";
      "module M where\nx : Set\n x = Set";
    ]

let unsupported_features_do_not_become_empty_successes () =
  List.iter rejected
    [
      "open import X";
      "postulate A : Set";
      "data A : Set where";
      "{-# OPTIONS --type-in-type #-}\nmodule M where";
      "{-# TERMINATING #-}\nf : Set\nf = f";
      "\xff";
    ]

let goals_are_visible_to_tools () =
  let file = parse "goal : Set\ngoal = {! later !}\n" in
  match (List.hd (Surface.declarations file)).body.form with
  | Surface.Goal -> ()
  | _ -> fail "a goal became an ordinary name"

let universes_and_resource_limits_are_checked () =
  let file = parse "U : Set₁\nU = Set\n" in
  (match (List.hd (Surface.declarations file)).signature.form with
  | Surface.Universe 1 -> ()
  | _ -> fail "subscript universe was lost");
  raises ~expected:"surface resource exhaustion"
    ~matches:(function Surface.Resource_exhausted -> true | _ -> false)
    (fun () ->
      ignore
        (Surface.parse ~max_nodes:0
           (Lexer.scan (Source.of_string "x : Set\nx = Set"))));
  invalid_argument (fun () ->
      ignore (Surface.parse ~max_depth:(-1) (Lexer.scan (Source.of_string ""))))

let () =
  run "surface"
    [
      case "identity views retain original syntax"
        identity_views_keep_the_original_syntax;
      case "dependent types and lambdas retain roles"
        dependent_and_lambda_forms_preserve_roles;
      case "layout and matching signatures are required"
        declaration_layout_and_signatures_are_required;
      case "unsupported features never become empty successes"
        unsupported_features_do_not_become_empty_successes;
      case "goals remain visible to tools" goals_are_visible_to_tools;
      case "universes and resource limits are checked"
        universes_and_resource_limits_are_checked;
    ]
