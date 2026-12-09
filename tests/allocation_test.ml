open Test_support

let iterations = 100000

(* Keep calls observable while measuring the callee, rather than a constant
   expression that the compiler can remove from the measurement loop. *)
let[@inline never] compare_sources left right =
  Source.equal_slice left ~start:0 right ~other_start:0 ~length:32

let measure name ~expected action =
  Gc.full_major ();
  let before = Gc.allocated_bytes () in
  let checksum = action () in
  let allocated = Gc.allocated_bytes () -. before in
  Printf.printf "allocation: %s iterations=%d bytes=%.0f checksum=%d\n%!" name
    iterations allocated checksum;
  equal_int ~expected checksum;
  (* Measuring boxes counters. Permit constant overhead, but reject even one
     allocated word per operation. Assertions run after the measured region. *)
  if allocated > 512. then
    failf "%s allocated %.0f bytes across %d operations" name allocated
      iterations

let source_comparison_has_no_per_operation_allocation () =
  let left = Source.of_string (String.make 32 'x') in
  let right = Source.of_string (String.make 32 'x') in
  measure "source_slice_comparison" ~expected:iterations (fun () ->
      let checksum = ref 0 in
      for _ = 1 to iterations do
        if compare_sources left right then incr checksum
      done;
      !checksum)

let allocator_handles_have_no_per_operation_allocation () =
  let arena = Allocator.create ~capacity:64 in
  measure "unboxed_allocator_handle" ~expected:(iterations * 8) (fun () ->
      let checksum = ref 0 in
      for _ = 1 to iterations do
        Allocator.reset arena;
        let allocation = Allocator.alloc arena ~size:8 ~alignment:8 in
        checksum := !checksum + allocation.#length
      done;
      !checksum)

let builder_reuse_has_no_per_operation_allocation () =
  let builder = Builder.create ~initial_capacity:64 ~limit:64 in
  measure "builder_capacity_reuse" ~expected:(iterations * 10) (fun () ->
      let checksum = ref 0 in
      for _ = 1 to iterations do
        Builder.clear builder;
        Builder.append builder "identifier";
        checksum := !checksum + Builder.length builder
      done;
      !checksum)

let interner_hits_have_no_per_operation_allocation () =
  let interner = Interner.create ~capacity:1 in
  let text = Source.of_string "identifier" in
  let expected = Interner.intern interner text ~start:0 ~length:10 in
  measure "interner_hit" ~expected:iterations (fun () ->
      let checksum = ref 0 in
      for _ = 1 to iterations do
        let found = Interner.intern interner text ~start:0 ~length:10 in
        if Interner.same found expected then incr checksum
      done;
      !checksum)

let cached_queries_have_no_per_operation_allocation () =
  let engine = Incremental.create () in
  let input = Incremental.input engine ~equal:Int.equal 42 in
  let query =
    Incremental.derive engine ~equal:Int.equal (fun reader ->
        Incremental.read reader (Incremental.source input))
  in
  ignore (Incremental.get engine query);
  measure "incremental_cached_read" ~expected:(iterations * 42) (fun () ->
      let checksum = ref 0 in
      for _ = 1 to iterations do
        checksum := !checksum + Incremental.get engine query
      done;
      !checksum)

let tracked_reads_have_no_per_operation_allocation () =
  let engine = Incremental.create () in
  let input = Incremental.input engine ~equal:Int.equal 42 in
  let query =
    Incremental.derive engine ~equal:Int.equal (fun reader ->
        ignore (Incremental.read reader (Incremental.source input));
        measure "incremental_tracked_read" ~expected:(iterations * 42)
          (fun () ->
            let checksum = ref 0 in
            for _ = 1 to iterations do
              checksum :=
                !checksum + Incremental.read reader (Incremental.source input)
            done;
            !checksum);
        42)
  in
  equal_int ~expected:42 (Incremental.get engine query)

let () =
  run "allocation"
    [
      case "source comparison has no per-operation allocation"
        source_comparison_has_no_per_operation_allocation;
      case "unboxed handles have no per-operation allocation"
        allocator_handles_have_no_per_operation_allocation;
      case "builder reuse has no per-operation allocation"
        builder_reuse_has_no_per_operation_allocation;
      case "interner hits have no per-operation allocation"
        interner_hits_have_no_per_operation_allocation;
      case "cached queries have no per-operation allocation"
        cached_queries_have_no_per_operation_allocation;
      case "tracked reads have no per-operation allocation"
        tracked_reads_have_no_per_operation_allocation;
    ]
