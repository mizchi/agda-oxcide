open Agx_core

let iterations = 100000

(* Keep the calls observable while measuring the callee instead of a constant
   expression optimized out of the measurement loop. *)
let[@inline never] compare_sources left right =
  Source.equal_slice left ~start:0 right ~other_start:0 ~length:32

let measure name action =
  Gc.full_major ();
  let before = Gc.allocated_bytes () in
  let checksum = action () in
  let allocated = Gc.allocated_bytes () -. before in
  Printf.printf "allocation: %s iterations=%d bytes=%.0f checksum=%d\n%!" name
    iterations allocated checksum;
  (* The measurement itself boxes counters. The bound permits constant overhead,
     but rejects even one allocated word per operation. *)
  if allocated > 512. then failwith (name ^ " allocated per operation")

let () =
  let left = Source.of_string (String.make 32 'x') in
  let right = Source.of_string (String.make 32 'x') in
  measure "source_slice_comparison" (fun () ->
      let checksum = ref 0 in
      for _ = 1 to iterations do
        if compare_sources left right then incr checksum
      done;
      !checksum);
  let arena = Allocator.create ~capacity:64 in
  measure "unboxed_allocator_handle" (fun () ->
      let checksum = ref 0 in
      for _ = 1 to iterations do
        Allocator.reset arena;
        let allocation = Allocator.alloc arena ~size:8 ~alignment:8 in
        checksum := !checksum + allocation.#length
      done;
      !checksum);
  let builder = Builder.create ~initial_capacity:64 ~limit:64 in
  measure "builder_capacity_reuse" (fun () ->
      let checksum = ref 0 in
      for _ = 1 to iterations do
        Builder.clear builder;
        Builder.append builder "identifier";
        checksum := !checksum + Builder.length builder
      done;
      !checksum);
  let interner = Interner.create ~capacity:1 in
  let text = Source.of_string "identifier" in
  let expected = Interner.intern interner text ~start:0 ~length:10 in
  measure "interner_hit" (fun () ->
      let checksum = ref 0 in
      for _ = 1 to iterations do
        let found = Interner.intern interner text ~start:0 ~length:10 in
        if Interner.same found expected then incr checksum
      done;
      !checksum);
  let engine = Incremental.create () in
  let input = Incremental.input engine ~equal:Int.equal 42 in
  let query =
    Incremental.derive engine ~equal:Int.equal (fun reader ->
        Incremental.read reader (Incremental.source input))
  in
  ignore (Incremental.get engine query);
  measure "incremental_cached_read" (fun () ->
      let checksum = ref 0 in
      for _ = 1 to iterations do
        checksum := !checksum + Incremental.get engine query
      done;
      !checksum)
