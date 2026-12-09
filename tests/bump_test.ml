open Agx_core

let require condition message = if not condition then failwith message
let rejects action = try action (); false with Invalid_argument _ -> true

let () =
  for capacity = 0 to 64 do
    for prefix = 0 to capacity do
      List.iter (fun alignment ->
        for size = 0 to capacity + 1 do
          let arena = Bump.create ~capacity in
          let _ = Bump.alloc arena ~size:prefix ~alignment:1 in
          let start = ((prefix + alignment - 1) / alignment) * alignment in
          let expected = start <= capacity && size <= capacity - start in
          let before = Bump.used arena in
          match Bump.alloc arena ~size ~alignment with
          | allocation ->
              require expected "overflowing allocation accepted";
              require (allocation.#offset = start) "incorrect alignment";
              require (Bump.valid arena allocation) "new handle invalid";
              for index = 0 to size - 1 do Bump.set arena allocation index 'x' done;
              require (Bump.copy arena allocation = String.make size 'x') "allocation content";
              Bump.reset arena;
              require (not (Bump.valid arena allocation)) "reset revived an old handle";
              require (rejects (fun () -> ignore (Bump.copy arena allocation))) "stale copy accepted"
          | exception Bump.Exhausted ->
              require (not expected) "fitting allocation rejected";
              require (Bump.used arena = before) "failed allocation changed cursor"
        done) [1; 2; 4; 8; 16; 128]
    done
  done;
  let arena = Bump.create ~capacity:8 in
  let other = Bump.create ~capacity:8 in
  let allocation = Bump.alloc arena ~size:1 ~alignment:1 in
  require (not (Bump.valid other allocation)) "foreign owner accepted";
  require (rejects (fun () -> Bump.set arena allocation 1 'x')) "out-of-bounds write";
  require (rejects (fun () -> ignore (Bump.get arena allocation (-1)))) "negative read";
  List.iter (fun alignment ->
    require (rejects (fun () -> let _ = Bump.alloc arena ~size:1 ~alignment in ())) "invalid alignment")
    [0; -1; 3; max_int];
  require (rejects (fun () -> let _ = Bump.alloc arena ~size:(-1) ~alignment:1 in ())) "negative size";
  print_endline "bump: exhaustive capacity/alignment cases, ownership, and stale handles passed"
