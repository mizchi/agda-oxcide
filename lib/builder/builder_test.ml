open Test_support

let chunked_appends_preserve_published_strings () =
  for initial_capacity = 0 to 16 do
    let builder = Builder.create ~initial_capacity ~limit:1024 in
    let reference = ref "" in
    List.iter
      (fun part ->
        let published = Builder.contents builder in
        Builder.append builder part;
        equal_string ~expected:!reference published;
        reference := !reference ^ part;
        equal_string ~expected:!reference (Builder.contents builder);
        equal_int ~expected:(String.length !reference) (Builder.length builder))
      [ ""; "a"; "\000"; "λ"; "\255"; String.make 200 'x' ];
    equal_string ~expected:!reference (Builder.contents builder)
  done

let clear_retains_capacity_for_reuse () =
  let builder = Builder.create ~initial_capacity:16 ~limit:64 in
  Builder.append builder "previous";
  let capacity = Builder.capacity builder in
  Builder.clear builder;
  equal_int ~expected:0 (Builder.length builder);
  equal_int ~expected:capacity (Builder.capacity builder);
  Builder.append_slice builder "01234" ~start:1 ~length:3;
  equal_string ~expected:"123" (Builder.contents builder)

let invalid_slices_leave_contents_unchanged () =
  let builder = Builder.create ~initial_capacity:0 ~limit:64 in
  Builder.append builder "original";
  List.iter
    (fun (start, length) ->
      invalid_argument (fun () ->
          Builder.append_slice builder "abc" ~start ~length);
      equal_string ~expected:"original" (Builder.contents builder))
    [ (-1, 1); (0, -1); (max_int, 0); (1, max_int) ]

let exceeding_the_limit_leaves_contents_unchanged () =
  let builder = Builder.create ~initial_capacity:0 ~limit:3 in
  Builder.append builder "abc";
  invalid_argument (fun () -> Builder.append builder "d");
  equal_string ~expected:"abc" (Builder.contents builder)

let capacity_must_fit_the_limit () =
  invalid_argument (fun () ->
      ignore (Builder.create ~initial_capacity:4 ~limit:3))

let byte_appends_copy_the_input_before_it_changes () =
  let builder = Builder.create ~initial_capacity:0 ~limit:8 in
  let input = Bytes.of_string "01234" in
  Builder.append_bytes_slice builder input ~start:1 ~length:3;
  Bytes.fill input 0 5 'x';
  equal_string ~expected:"123" (Builder.contents builder);
  List.iter
    (fun (start, length) ->
      invalid_argument (fun () ->
          Builder.append_bytes_slice builder input ~start ~length))
    [ (-1, 1); (0, -1); (1, max_int) ];
  equal_string ~expected:"123" (Builder.contents builder)

let () =
  run "builder"
    [
      case "chunked appends preserve published strings"
        chunked_appends_preserve_published_strings;
      case "clear retains capacity for reuse" clear_retains_capacity_for_reuse;
      case "invalid slices preserve contents"
        invalid_slices_leave_contents_unchanged;
      case "limit failures preserve contents"
        exceeding_the_limit_leaves_contents_unchanged;
      case "capacity fits the configured limit" capacity_must_fit_the_limit;
      case "byte appends copy before input mutation"
        byte_appends_copy_the_input_before_it_changes;
    ]
