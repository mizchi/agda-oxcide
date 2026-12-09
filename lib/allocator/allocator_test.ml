open Test_support

let invalid_allocation exercise =
  invalid_argument (fun () ->
      let _ = exercise () in
      ())

let capacity_and_alignment_agree_with_integer_arithmetic () =
  for capacity = 0 to 64 do
    for prefix = 0 to capacity do
      List.iter
        (fun alignment ->
          for size = 0 to capacity + 1 do
            let arena = Allocator.create ~capacity in
            let _ = Allocator.alloc arena ~size:prefix ~alignment:1 in
            let start = (prefix + alignment - 1) / alignment * alignment in
            let expected = start <= capacity && size <= capacity - start in
            let before = Allocator.used arena in
            match Allocator.alloc arena ~size ~alignment with
            | allocation ->
                require expected "an overflowing allocation succeeded";
                equal_int ~expected:start allocation.#offset;
                require
                  (Allocator.valid arena allocation)
                  "a new handle is invalid";
                for index = 0 to size - 1 do
                  Allocator.set arena allocation index 'x'
                done;
                equal_string ~expected:(String.make size 'x')
                  (Allocator.copy arena allocation);
                Allocator.reset arena;
                require
                  (not (Allocator.valid arena allocation))
                  "reset revived an old handle";
                invalid_argument (fun () ->
                    ignore (Allocator.copy arena allocation))
            | exception Allocator.Exhausted ->
                require (not expected) "a fitting allocation was refused";
                equal_int ~expected:before (Allocator.used arena)
          done)
        [ 1; 2; 4; 8; 16; 128 ]
    done
  done

let handles_are_scoped_to_their_owner () =
  let arena = Allocator.create ~capacity:8 in
  let other = Allocator.create ~capacity:8 in
  let allocation = Allocator.alloc arena ~size:1 ~alignment:1 in
  require (not (Allocator.valid other allocation)) "a foreign handle is valid";
  invalid_argument (fun () -> ignore (Allocator.copy other allocation))

let byte_access_respects_allocation_bounds () =
  let arena = Allocator.create ~capacity:8 in
  let allocation = Allocator.alloc arena ~size:1 ~alignment:1 in
  Allocator.set arena allocation 0 'x';
  require (Allocator.get arena allocation 0 = 'x') "byte write was lost";
  List.iter
    (fun index ->
      invalid_argument (fun () -> Allocator.set arena allocation index 'y');
      invalid_argument (fun () -> ignore (Allocator.get arena allocation index)))
    [ -1; 1; min_int; max_int ];
  equal_string ~expected:"x" (Allocator.copy arena allocation)

let invalid_parameters_leave_the_cursor_unchanged () =
  let arena = Allocator.create ~capacity:8 in
  List.iter
    (fun alignment ->
      invalid_allocation (fun () -> Allocator.alloc arena ~size:1 ~alignment);
      equal_int ~expected:0 (Allocator.used arena))
    [ 0; -1; 3; max_int ];
  invalid_allocation (fun () -> Allocator.alloc arena ~size:(-1) ~alignment:1);
  equal_int ~expected:0 (Allocator.used arena);
  invalid_argument (fun () -> ignore (Allocator.create ~capacity:(-1)))

let () =
  run "allocator"
    [
      case "exhaustive capacity and alignment agree with arithmetic"
        capacity_and_alignment_agree_with_integer_arithmetic;
      case "handles are scoped to their owner" handles_are_scoped_to_their_owner;
      case "byte access respects allocation bounds"
        byte_access_respects_allocation_bounds;
      case "invalid parameters preserve the cursor"
        invalid_parameters_leave_the_cursor_unchanged;
    ]
