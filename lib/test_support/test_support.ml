type case = { name : string; exercise : unit -> unit }

exception Assertion_failed of string

let fail message = raise (Assertion_failed message)
let failf format = Printf.ksprintf fail format
let require condition message = if not condition then fail message

let equal_int ~expected actual =
  if expected <> actual then failf "expected %d, got %d" expected actual

let equal_string ~expected actual =
  if not (String.equal expected actual) then
    failf "expected %S, got %S" expected actual

let same expected actual =
  require (expected == actual) "expected the same object"

let raises ~expected ~matches exercise =
  match exercise () with
  | () -> failf "expected %s, but the operation succeeded" expected
  | exception error ->
      if not (matches error) then
        failf "expected %s, got %s" expected (Printexc.to_string error)

let invalid_argument exercise =
  raises ~expected:"Invalid_argument"
    ~matches:(function Invalid_argument _ -> true | _ -> false)
    exercise

let case name exercise = { name; exercise }

let run suite cases =
  Printexc.record_backtrace true;
  List.iter
    (fun test ->
      match test.exercise () with
      | () -> ()
      | exception error ->
          let backtrace = Printexc.get_raw_backtrace () in
          let context =
            Printf.sprintf "%s / %s: %s" suite test.name
              (Printexc.to_string error)
          in
          Printexc.raise_with_backtrace (Failure context) backtrace)
    cases;
  Printf.printf "%s: %d named cases passed\n%!" suite (List.length cases)
