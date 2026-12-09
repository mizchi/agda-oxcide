open Test_support

let is_assertion = function Assertion_failed _ -> true | _ -> false

let matching_values_succeed () =
  equal_int ~expected:42 42;
  equal_string ~expected:"λ\000" "λ\000";
  let value = ref 1 in
  same value value

let mismatches_are_assertion_failures () =
  raises ~expected:"Assertion_failed" ~matches:is_assertion (fun () ->
      equal_int ~expected:1 2);
  raises ~expected:"Assertion_failed" ~matches:is_assertion (fun () ->
      equal_string ~expected:"left" "right")

let wrong_exceptions_do_not_pass () =
  raises ~expected:"Assertion_failed" ~matches:is_assertion (fun () ->
      invalid_argument (fun () -> raise Not_found))

let successful_operations_do_not_count_as_rejections () =
  raises ~expected:"Assertion_failed" ~matches:is_assertion (fun () ->
      invalid_argument (fun () -> ()))

let failures_retain_the_case_name () =
  let exercise () =
    run "example" [ case "named failure" (fun () -> fail "details") ]
  in
  raises ~expected:"named suite failure"
    ~matches:(function
      | Failure message ->
          String.starts_with ~prefix:"example / named failure:" message
      | _ -> false)
    exercise

let () =
  run "test_support"
    [
      case "matching values succeed" matching_values_succeed;
      case "mismatches are assertion failures" mismatches_are_assertion_failures;
      case "wrong exceptions fail" wrong_exceptions_do_not_pass;
      case "success is not rejection"
        successful_operations_do_not_count_as_rejections;
      case "failure diagnostics retain the case" failures_retain_the_case_name;
    ]
