open Test_support

let intern table spelling =
  Interner.intern table
    (Source.of_string spelling)
    ~start:0 ~length:(String.length spelling)

let resource_exhausted expected exercise =
  raises ~expected:"the configured interner resource limit"
    ~matches:(function
      | Interner.Resource_exhausted actual -> actual = expected | _ -> false)
    exercise

let equal_spellings_share_one_symbol () =
  let table = Interner.create ~capacity:512 in
  let source = Source.of_string "xxλ\000\255yy" in
  let first = Interner.intern table source ~start:2 ~length:4 in
  same first (intern table "λ\000\255");
  equal_string ~expected:"λ\000\255" (Interner.text table first);
  equal_int ~expected:1 (Interner.length table);
  equal_int ~expected:4 (Interner.retained_bytes table)

let all_byte_values_preserve_their_spelling () =
  let table = Interner.create ~capacity:512 in
  let symbols =
    Array.init 256 (fun byte ->
        let spelling = String.make 1 (Char.chr byte) in
        let symbol = intern table spelling in
        equal_string ~expected:spelling (Interner.text table symbol);
        same symbol (intern table spelling);
        symbol)
  in
  Array.iteri
    (fun byte symbol ->
      same symbol (intern table (String.make 1 (Char.chr byte))))
    symbols;
  equal_int ~expected:256 (Interner.length table);
  equal_int ~expected:256 (Interner.retained_bytes table)

let capacity_failure_preserves_existing_symbols () =
  let table = Interner.create ~capacity:1 in
  let empty = intern table "" in
  raises ~expected:"Capacity_exhausted"
    ~matches:(function Interner.Capacity_exhausted -> true | _ -> false)
    (fun () -> ignore (intern table "x"));
  same empty (Interner.intern table (Source.of_string "x") ~start:1 ~length:0);
  equal_int ~expected:1 (Interner.length table);
  equal_int ~expected:0 (Interner.retained_bytes table)

let byte_budget_counts_only_new_spellings () =
  let table =
    Interner.create_with_limits ~capacity:8 ~max_bytes:3 ~max_length:8
      ~max_bucket_length:8
  in
  let original = intern table "abc" in
  resource_exhausted Interner.Retained_bytes (fun () ->
      ignore (intern table "d"));
  same original (intern table "abc");
  ignore (intern table "");
  equal_int ~expected:2 (Interner.length table);
  equal_int ~expected:3 (Interner.retained_bytes table);
  equal_string ~expected:"abc" (Interner.text table original)

let spelling_budget_is_checked_before_insertion () =
  let table =
    Interner.create_with_limits ~capacity:8 ~max_bytes:64 ~max_length:3
      ~max_bucket_length:8
  in
  let original = intern table "abc" in
  resource_exhausted Interner.Spelling_bytes (fun () ->
      ignore (intern table "abcd"));
  same original (intern table "abc");
  equal_int ~expected:1 (Interner.length table);
  equal_int ~expected:3 (Interner.retained_bytes table)

let collision_failure_preserves_the_table () =
  let table =
    Interner.create_with_limits ~capacity:4 ~max_bytes:64 ~max_length:8
      ~max_bucket_length:1
  in
  let original = intern table "a" in
  (* These one-byte spellings have the same parity for every seed. The second
     insertion grows the table from one to two buckets before checking its cap. *)
  resource_exhausted Interner.Collision_chain (fun () ->
      ignore (intern table "c"));
  same original (intern table "a");
  equal_int ~expected:1 (Interner.length table);
  equal_int ~expected:1 (Interner.retained_bytes table);
  equal_string ~expected:"b" (Interner.text table (intern table "b"));
  same original (intern table "a")

let zero_limits_have_explicit_meaning () =
  let table =
    Interner.create_with_limits ~capacity:1 ~max_bytes:0 ~max_length:0
      ~max_bucket_length:1
  in
  let empty = intern table "" in
  same empty (intern table "");
  resource_exhausted Interner.Spelling_bytes (fun () ->
      ignore (intern table "x"));
  let no_chains =
    Interner.create_with_limits ~capacity:1 ~max_bytes:1 ~max_length:1
      ~max_bucket_length:0
  in
  resource_exhausted Interner.Collision_chain (fun () ->
      ignore (intern no_chains ""));
  equal_int ~expected:0 (Interner.length no_chains);
  equal_int ~expected:0 (Interner.retained_bytes no_chains)

let default_spelling_limit_is_enforced () =
  let table = Interner.create ~capacity:1 in
  let oversized = String.make ((1024 * 1024) + 1) 'x' in
  resource_exhausted Interner.Spelling_bytes (fun () ->
      ignore (intern table oversized));
  equal_int ~expected:0 (Interner.length table);
  equal_int ~expected:0 (Interner.retained_bytes table)

let owners_ranges_and_limits_are_checked () =
  let table = Interner.create ~capacity:1 in
  let foreign = intern (Interner.create ~capacity:1) "x" in
  invalid_argument (fun () -> ignore (Interner.text table foreign));
  List.iter
    (fun (start, length) ->
      invalid_argument (fun () ->
          ignore (Interner.intern table (Source.of_string "abc") ~start ~length)))
    [ (-1, 1); (0, -1); (max_int, 0); (1, max_int) ];
  List.iter
    (fun (capacity, max_bytes, max_length, max_bucket_length) ->
      invalid_argument (fun () ->
          ignore
            (Interner.create_with_limits ~capacity ~max_bytes ~max_length
               ~max_bucket_length)))
    [ (-1, 0, 0, 0); (0, -1, 0, 0); (0, 0, -1, 0); (0, 0, 0, -1) ];
  invalid_argument (fun () -> ignore (Interner.create ~capacity:(-1)))

let oversized_accounting_limits_do_not_overflow () =
  let table =
    Interner.create_with_limits ~capacity:max_int ~max_bytes:max_int
      ~max_length:max_int ~max_bucket_length:max_int
  in
  let original = intern table "abc" in
  same original (intern table "abc");
  equal_int ~expected:3 (Interner.retained_bytes table)

let dense_identities_are_canonical_and_owner_scoped () =
  let table = Interner.create ~capacity:3 in
  let first = intern table "first" in
  let second = intern table "second" in
  equal_int ~expected:0 (Interner.index table first);
  equal_int ~expected:1 (Interner.index table second);
  equal_int ~expected:0 (Interner.index table (intern table "first"));
  invalid_argument (fun () ->
      ignore (Interner.index (Interner.create ~capacity:1) first))

let lookup_misses_do_not_consume_capacity_or_identity () =
  let table = Interner.create ~capacity:1 in
  let lookup text =
    Interner.lookup table (Source.of_string text) ~start:0
      ~length:(String.length text)
  in
  for _ = 1 to 100 do
    require (lookup "missing" = None) "a missing spelling was invented"
  done;
  equal_int ~expected:0 (Interner.length table);
  equal_int ~expected:0 (Interner.retained_bytes table);
  let symbol = intern table "present" in
  same symbol (Option.get (lookup "present"));
  require (lookup "missing" = None) "a full table inserted a miss";
  equal_int ~expected:0 (Interner.index table symbol)

let () =
  run "interner"
    [
      case "equal spellings share one symbol" equal_spellings_share_one_symbol;
      case "all byte values retain their spelling"
        all_byte_values_preserve_their_spelling;
      case "capacity failures preserve existing symbols"
        capacity_failure_preserves_existing_symbols;
      case "byte budgets count only new spellings"
        byte_budget_counts_only_new_spellings;
      case "spelling limits precede insertion"
        spelling_budget_is_checked_before_insertion;
      case "collision failures preserve the table"
        collision_failure_preserves_the_table;
      case "zero limits have explicit meaning" zero_limits_have_explicit_meaning;
      case "the default spelling limit is enforced"
        default_spelling_limit_is_enforced;
      case "owners, ranges, and limits are checked"
        owners_ranges_and_limits_are_checked;
      case "large accounting limits do not overflow"
        oversized_accounting_limits_do_not_overflow;
      case "dense identities are canonical and owner-scoped"
        dense_identities_are_canonical_and_owner_scoped;
      case "lookup misses do not consume capacity or identity"
        lookup_misses_do_not_consume_capacity_or_identity;
    ]
