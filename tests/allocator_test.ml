open Agx_core

let require condition message = if not condition then failwith message

let rejects action =
  try
    action ();
    false
  with Invalid_argument _ -> true

let () =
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
                require expected "overflowing allocation accepted";
                require (allocation.#offset = start) "incorrect alignment";
                require (Allocator.valid arena allocation) "new handle invalid";
                for index = 0 to size - 1 do
                  Allocator.set arena allocation index 'x'
                done;
                require
                  (Allocator.copy arena allocation = String.make size 'x')
                  "allocation content";
                Allocator.reset arena;
                require
                  (not (Allocator.valid arena allocation))
                  "reset revived an old handle";
                require
                  (rejects (fun () -> ignore (Allocator.copy arena allocation)))
                  "stale copy accepted"
            | exception Allocator.Exhausted ->
                require (not expected) "fitting allocation rejected";
                require
                  (Allocator.used arena = before)
                  "failed allocation changed cursor"
          done)
        [ 1; 2; 4; 8; 16; 128 ]
    done
  done;
  let arena = Allocator.create ~capacity:8 in
  let other = Allocator.create ~capacity:8 in
  let allocation = Allocator.alloc arena ~size:1 ~alignment:1 in
  require (not (Allocator.valid other allocation)) "foreign owner accepted";
  require
    (rejects (fun () -> Allocator.set arena allocation 1 'x'))
    "out-of-bounds write";
  require
    (rejects (fun () -> ignore (Allocator.get arena allocation (-1))))
    "negative read";
  List.iter
    (fun alignment ->
      require
        (rejects (fun () ->
             let _ = Allocator.alloc arena ~size:1 ~alignment in
             ()))
        "invalid alignment")
    [ 0; -1; 3; max_int ];
  require
    (rejects (fun () ->
         let _ = Allocator.alloc arena ~size:(-1) ~alignment:1 in
         ()))
    "negative size";
  print_endline
    "allocator: exhaustive capacity/alignment cases, ownership, and stale \
     handles passed"
