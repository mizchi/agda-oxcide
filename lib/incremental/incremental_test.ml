open Test_support

type pipeline = {
  engine : Incremental.engine;
  input : int Incremental.input;
  unused : int Incremental.input;
  parity : int Incremental.query;
  downstream : int Incremental.query;
}

let pipeline () =
  let engine = Incremental.create () in
  let input = Incremental.input engine ~equal:Int.equal 2 in
  let unused = Incremental.input engine ~equal:Int.equal 0 in
  let parity =
    Incremental.derive engine ~equal:Int.equal (fun reader ->
        Incremental.read reader (Incremental.source input) mod 2)
  in
  let downstream =
    Incremental.derive engine ~equal:Int.equal (fun reader ->
        10 + Incremental.read reader parity)
  in
  { engine; input; unused; parity; downstream }

let unrelated_changes_reuse_cached_results () =
  let p = pipeline () in
  equal_int ~expected:10 (Incremental.get p.engine p.downstream);
  Incremental.set p.engine p.unused 1;
  equal_int ~expected:10 (Incremental.get p.engine p.downstream);
  equal_int ~expected:1 (Incremental.executions p.parity);
  equal_int ~expected:1 (Incremental.executions p.downstream)

let equal_results_backdate_and_changed_results_propagate () =
  let p = pipeline () in
  ignore (Incremental.get p.engine p.downstream);
  Incremental.set p.engine p.input 4;
  equal_int ~expected:10 (Incremental.get p.engine p.downstream);
  equal_int ~expected:2 (Incremental.executions p.parity);
  equal_int ~expected:1 (Incremental.executions p.downstream);
  Incremental.set p.engine p.input 5;
  equal_int ~expected:11 (Incremental.get p.engine p.downstream);
  equal_int ~expected:2 (Incremental.executions p.downstream);
  Incremental.set p.engine p.input 5;
  ignore (Incremental.get p.engine p.downstream);
  equal_int ~expected:3 (Incremental.executions p.parity)

let equal_results_preserve_the_published_object () =
  let p = pipeline () in
  let query =
    Incremental.derive p.engine
      ~equal:(fun left right -> !left = !right)
      (fun reader ->
        ref (Incremental.read reader (Incremental.source p.input) mod 2))
  in
  let original = Incremental.get p.engine query in
  Incremental.set p.engine p.input 4;
  same original (Incremental.get p.engine query);
  equal_int ~expected:2 (Incremental.executions query)

let branch_changes_replace_obsolete_dependencies () =
  let p = pipeline () in
  let branch = Incremental.input p.engine ~equal:Bool.equal true in
  let conditional =
    Incremental.derive p.engine ~equal:Int.equal (fun reader ->
        if Incremental.read reader (Incremental.source branch) then
          Incremental.read reader (Incremental.source p.input)
        else Incremental.read reader (Incremental.source p.unused))
  in
  equal_int ~expected:2 (Incremental.get p.engine conditional);
  Incremental.set p.engine branch false;
  equal_int ~expected:0 (Incremental.get p.engine conditional);
  let calls = Incremental.executions conditional in
  Incremental.set p.engine p.input 8;
  equal_int ~expected:0 (Incremental.get p.engine conditional);
  equal_int ~expected:calls (Incremental.executions conditional)

let readers_expire_when_their_evaluation_finishes () =
  let p = pipeline () in
  let saved = ref None in
  let query =
    Incremental.derive p.engine ~equal:Int.equal (fun reader ->
        saved := Some reader;
        Incremental.read reader (Incremental.source p.input))
  in
  ignore (Incremental.get p.engine query);
  match !saved with
  | Some reader ->
      invalid_argument (fun () -> ignore (Incremental.read reader p.parity))
  | None -> fail "the query did not save its reader"

let computation_failures_do_not_poison_the_cache () =
  let p = pipeline () in
  let query =
    Incremental.derive p.engine ~equal:Int.equal (fun reader ->
        let value = Incremental.read reader (Incremental.source p.input) in
        if value = 9 then failwith "expected query failure" else value)
  in
  equal_int ~expected:2 (Incremental.get p.engine query);
  Incremental.set p.engine p.input 9;
  raises ~expected:"the computation failure"
    ~matches:(function
      | Failure message -> message = "expected query failure" | _ -> false)
    (fun () -> ignore (Incremental.get p.engine query));
  Incremental.set p.engine p.input 10;
  equal_int ~expected:10 (Incremental.get p.engine query)

let equality_failures_do_not_publish_the_new_result () =
  let p = pipeline () in
  let query =
    Incremental.derive p.engine
      ~equal:(fun previous value ->
        if value = 9 then failwith "expected equality failure";
        previous = value)
      (fun reader -> Incremental.read reader (Incremental.source p.input))
  in
  equal_int ~expected:2 (Incremental.get p.engine query);
  Incremental.set p.engine p.input 9;
  for _ = 1 to 2 do
    raises ~expected:"the equality failure"
      ~matches:(function
        | Failure message -> message = "expected equality failure" | _ -> false)
      (fun () -> ignore (Incremental.get p.engine query))
  done;
  equal_int ~expected:3 (Incremental.executions query);
  Incremental.set p.engine p.input 10;
  equal_int ~expected:10 (Incremental.get p.engine query)

let cycles_remain_detectable_after_a_failed_attempt () =
  let engine = Incremental.create () in
  let recursive = ref None in
  let query =
    Incremental.derive engine ~equal:Int.equal (fun reader ->
        match !recursive with
        | Some self -> Incremental.read reader self
        | None -> 0)
  in
  recursive := Some query;
  for _ = 1 to 2 do
    raises ~expected:"Cycle"
      ~matches:(function Incremental.Cycle _ -> true | _ -> false)
      (fun () -> ignore (Incremental.get engine query))
  done

let evaluation_rejects_mutation_and_untracked_reads () =
  let p = pipeline () in
  let mutating =
    Incremental.derive p.engine ~equal:Int.equal (fun _ ->
        Incremental.set p.engine p.input 0;
        0)
  in
  invalid_argument (fun () -> ignore (Incremental.get p.engine mutating));
  equal_int ~expected:2 (Incremental.get p.engine (Incremental.source p.input));
  let hidden =
    Incremental.derive p.engine ~equal:Int.equal (fun _ ->
        Incremental.get p.engine p.parity)
  in
  invalid_argument (fun () -> ignore (Incremental.get p.engine hidden))

let cross_engine_access_cannot_bypass_the_reader () =
  let p = pipeline () in
  let other = Incremental.create () in
  let input = Incremental.input other ~equal:Int.equal 42 in
  invalid_argument (fun () -> ignore (Incremental.get other p.parity));
  let hidden_read =
    Incremental.derive p.engine ~equal:Int.equal (fun _ ->
        Incremental.get other (Incremental.source input))
  in
  invalid_argument (fun () -> ignore (Incremental.get p.engine hidden_read));
  let hidden_write =
    Incremental.derive p.engine ~equal:Int.equal (fun _ ->
        Incremental.set other input 43;
        0)
  in
  invalid_argument (fun () -> ignore (Incremental.get p.engine hidden_write));
  equal_int ~expected:42 (Incremental.get other (Incremental.source input))

let independent_domains_have_independent_evaluation_guards () =
  let engine = Incremental.create () in
  let query =
    Incremental.derive engine ~equal:Int.equal (fun _ ->
        (* One isolated domain tests guard ownership; this is not a production pool. *)
        let worker =
          (Domain.Safe.spawn [@alert "-do_not_spawn_domains"]) (fun () ->
              let isolated = Incremental.create () in
              let value = Incremental.input isolated ~equal:Int.equal 7 in
              Incremental.get isolated (Incremental.source value))
        in
        Domain.join worker)
  in
  equal_int ~expected:7 (Incremental.get engine query)

let incremental_results_agree_with_fresh_evaluation () =
  let p = pipeline () in
  for value = 0 to 1000 do
    Incremental.set p.engine p.input value;
    equal_int
      ~expected:(10 + (value mod 2))
      (Incremental.get p.engine p.downstream)
  done

let resource_exhausted expected exercise =
  raises ~expected:"the configured query resource limit"
    ~matches:(function
      | Incremental.Resource_exhausted actual -> actual = expected | _ -> false)
    exercise

let work_exhaustion_allows_a_later_recomputation () =
  let engine = Incremental.create ~max_steps:3 () in
  let input = Incremental.input engine ~equal:Int.equal 2 in
  let query =
    Incremental.derive engine ~equal:Int.equal (fun reader ->
        let repetitions = Incremental.read reader (Incremental.source input) in
        for _ = 1 to repetitions do
          ignore (Incremental.read reader (Incremental.source input))
        done;
        repetitions)
  in
  for _ = 1 to 2 do
    resource_exhausted Incremental.Work_steps (fun () ->
        ignore (Incremental.get engine query))
  done;
  Incremental.set engine input 0;
  equal_int ~expected:0 (Incremental.get engine query);
  equal_int ~expected:3 (Incremental.executions query);
  equal_int ~expected:0 (Incremental.get engine query)

let depth_exhaustion_unwinds_the_active_chain () =
  let engine = Incremental.create ~max_depth:2 () in
  let branch = Incremental.input engine ~equal:Bool.equal true in
  let leaf = Incremental.derive engine ~equal:Int.equal (fun _ -> 7) in
  let middle =
    Incremental.derive engine ~equal:Int.equal (fun reader ->
        Incremental.read reader leaf)
  in
  let root =
    Incremental.derive engine ~equal:Int.equal (fun reader ->
        if Incremental.read reader (Incremental.source branch) then
          Incremental.read reader middle
        else 0)
  in
  for _ = 1 to 2 do
    resource_exhausted Incremental.Dependency_depth (fun () ->
        ignore (Incremental.get engine root))
  done;
  Incremental.set engine branch false;
  equal_int ~expected:0 (Incremental.get engine root);
  equal_int ~expected:7 (Incremental.get engine middle)

let zero_and_negative_query_limits_are_explicit () =
  let no_work = Incremental.create ~max_steps:0 () in
  let input = Incremental.input no_work ~equal:Int.equal 42 in
  resource_exhausted Incremental.Work_steps (fun () ->
      ignore (Incremental.get no_work (Incremental.source input)));
  let no_depth = Incremental.create ~max_steps:1 ~max_depth:0 () in
  let input = Incremental.input no_depth ~equal:Int.equal 42 in
  equal_int ~expected:42 (Incremental.get no_depth (Incremental.source input));
  let query = Incremental.derive no_depth ~equal:Int.equal (fun _ -> 0) in
  resource_exhausted Incremental.Dependency_depth (fun () ->
      ignore (Incremental.get no_depth query));
  invalid_argument (fun () -> ignore (Incremental.create ~max_steps:(-1) ()));
  invalid_argument (fun () -> ignore (Incremental.create ~max_depth:(-1) ()))

let default_depth_bounds_cached_dependency_revalidation () =
  let engine = Incremental.create () in
  let input = Incremental.input engine ~equal:Int.equal 0 in
  let previous = ref (Incremental.source input) in
  for _ = 1 to 5000 do
    let dependency = !previous in
    let query =
      Incremental.derive engine ~equal:Int.equal (fun reader ->
          Incremental.read reader dependency)
    in
    equal_int ~expected:0 (Incremental.get engine query);
    previous := query
  done;
  Incremental.set engine input 1;
  for _ = 1 to 2 do
    resource_exhausted Incremental.Dependency_depth (fun () ->
        ignore (Incremental.get engine !previous))
  done;
  equal_int ~expected:1 (Incremental.get engine (Incremental.source input))

let saturated_dependency_memo_keeps_all_reads_tracked () =
  let engine = Incremental.create () in
  let inputs =
    Array.init 80 (fun index ->
        Incremental.input engine ~equal:Int.equal (index + 1))
  in
  let query =
    Incremental.derive engine ~equal:Int.equal (fun reader ->
        let total = ref 0 in
        Array.iter
          (fun input ->
            total := !total + Incremental.read reader (Incremental.source input))
          inputs;
        !total + Incremental.read reader (Incremental.source inputs.(64)))
  in
  equal_int ~expected:(3240 + 65) (Incremental.get engine query);
  Incremental.set engine inputs.(64) 999;
  equal_int ~expected:(3240 - 65 + 999 + 999) (Incremental.get engine query);
  Incremental.set engine inputs.(0) 0;
  equal_int ~expected:(3240 - 65 + 999 + 999 - 1) (Incremental.get engine query)

let () =
  run "incremental"
    [
      case "unrelated changes reuse cached results"
        unrelated_changes_reuse_cached_results;
      case "equal results backdate and changed results propagate"
        equal_results_backdate_and_changed_results_propagate;
      case "equal results preserve the published object"
        equal_results_preserve_the_published_object;
      case "branch changes replace obsolete dependencies"
        branch_changes_replace_obsolete_dependencies;
      case "readers expire after evaluation"
        readers_expire_when_their_evaluation_finishes;
      case "computation failures do not poison the cache"
        computation_failures_do_not_poison_the_cache;
      case "equality failures do not publish results"
        equality_failures_do_not_publish_the_new_result;
      case "cycles remain detectable after failure"
        cycles_remain_detectable_after_a_failed_attempt;
      case "evaluation rejects mutation and hidden reads"
        evaluation_rejects_mutation_and_untracked_reads;
      case "cross-engine access cannot bypass readers"
        cross_engine_access_cannot_bypass_the_reader;
      case "independent domains have independent guards"
        independent_domains_have_independent_evaluation_guards;
      case "incremental results agree with 1,001 fresh evaluations"
        incremental_results_agree_with_fresh_evaluation;
      case "work exhaustion allows later recomputation"
        work_exhaustion_allows_a_later_recomputation;
      case "depth exhaustion unwinds the active chain"
        depth_exhaustion_unwinds_the_active_chain;
      case "zero and negative query limits are explicit"
        zero_and_negative_query_limits_are_explicit;
      case "default depth bounds 5,000 cached dependencies"
        default_depth_bounds_cached_dependency_revalidation;
      case "a saturated dependency memo retains every read"
        saturated_dependency_memo_keeps_all_reads_tracked;
    ]
