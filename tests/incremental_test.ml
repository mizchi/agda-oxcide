open Agx_core

let require condition message = if not condition then failwith message

let rejects action =
  try
    action ();
    false
  with Invalid_argument _ -> true

let () =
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
  require (Incremental.get engine downstream = 10) "initial result";
  Incremental.set engine unused 1;
  require
    (Incremental.get engine downstream = 10
    && Incremental.executions parity = 1
    && Incremental.executions downstream = 1)
    "unrelated input invalidation";
  Incremental.set engine input 4;
  require
    (Incremental.get engine downstream = 10
    && Incremental.executions parity = 2
    && Incremental.executions downstream = 1)
    "equal result did not backdate";
  Incremental.set engine input 5;
  require
    (Incremental.get engine downstream = 11
    && Incremental.executions downstream = 2)
    "changed result did not propagate";
  Incremental.set engine input 5;
  ignore (Incremental.get engine downstream);
  require (Incremental.executions parity = 3) "equal input recomputed";
  let branch = Incremental.input engine ~equal:Bool.equal true in
  let conditional =
    Incremental.derive engine ~equal:Int.equal (fun reader ->
        if Incremental.read reader (Incremental.source branch) then
          Incremental.read reader (Incremental.source input)
        else Incremental.read reader (Incremental.source unused))
  in
  require (Incremental.get engine conditional = 5) "conditional result";
  Incremental.set engine branch false;
  require (Incremental.get engine conditional = 1) "branch switch";
  let calls = Incremental.executions conditional in
  Incremental.set engine input 8;
  require
    (Incremental.get engine conditional = 1
    && Incremental.executions conditional = calls)
    "obsolete dependency retained";
  let saved_reader = ref None in
  let saves_reader =
    Incremental.derive engine ~equal:Int.equal (fun reader ->
        saved_reader := Some reader;
        Incremental.read reader (Incremental.source input))
  in
  ignore (Incremental.get engine saves_reader);
  (match !saved_reader with
  | Some reader ->
      require
        (rejects (fun () -> ignore (Incremental.read reader parity)))
        "expired reader"
  | None -> failwith "missing reader");
  let throwing =
    Incremental.derive engine ~equal:Int.equal (fun reader ->
        let value = Incremental.read reader (Incremental.source input) in
        if value = 9 then failwith "expected query failure" else value)
  in
  require (Incremental.get engine throwing = 8) "initial fallible result";
  Incremental.set engine input 9;
  let failed =
    try
      ignore (Incremental.get engine throwing);
      false
    with Failure _ -> true
  in
  require failed "query failure swallowed";
  Incremental.set engine input 10;
  require (Incremental.get engine throwing = 10) "failure poisoned cache";
  let recursive = ref None in
  let cyclic =
    Incremental.derive engine ~equal:Int.equal (fun reader ->
        match !recursive with
        | Some self -> Incremental.read reader self
        | None -> 0)
  in
  recursive := Some cyclic;
  let cycle =
    try
      ignore (Incremental.get engine cyclic);
      false
    with Incremental.Cycle _ -> true
  in
  require cycle "cycle accepted";
  let mutating =
    Incremental.derive engine ~equal:Int.equal (fun _ ->
        Incremental.set engine input 0;
        0)
  in
  require
    (rejects (fun () -> ignore (Incremental.get engine mutating)))
    "mutation during query";
  require
    (Incremental.get engine (Incremental.source input) = 10)
    "failed mutation changed input";
  let hidden_read =
    Incremental.derive engine ~equal:Int.equal (fun _ ->
        Incremental.get engine parity)
  in
  require
    (rejects (fun () -> ignore (Incremental.get engine hidden_read)))
    "untracked read accepted";
  let other_engine = Incremental.create () in
  require
    (rejects (fun () -> ignore (Incremental.get other_engine parity)))
    "foreign query accepted";
  let other_input = Incremental.input other_engine ~equal:Int.equal 42 in
  let cross_engine_read =
    Incremental.derive engine ~equal:Int.equal (fun _ ->
        Incremental.get other_engine (Incremental.source other_input))
  in
  require
    (rejects (fun () -> ignore (Incremental.get engine cross_engine_read)))
    "untracked cross-engine read accepted";
  let cross_engine_write =
    Incremental.derive engine ~equal:Int.equal (fun _ ->
        Incremental.set other_engine other_input 43;
        0)
  in
  require
    (rejects (fun () -> ignore (Incremental.get engine cross_engine_write)))
    "cross-engine mutation during evaluation accepted";
  require
    (Incremental.get other_engine (Incremental.source other_input) = 42)
    "cross-engine failure changed an input or poisoned evaluation context";
  let isolated_domain =
    Incremental.derive engine ~equal:Int.equal (fun _ ->
        (* This isolated test starts one domain, without a production domain pool. *)
        let worker =
          (Domain.Safe.spawn [@alert "-do_not_spawn_domains"]) (fun () ->
              let isolated = Incremental.create () in
              let value = Incremental.input isolated ~equal:Int.equal 7 in
              Incremental.get isolated (Incremental.source value))
        in
        Domain.join worker)
  in
  require
    (Incremental.get engine isolated_domain = 7)
    "evaluation guard leaked across domains";
  for value = 0 to 1000 do
    Incremental.set engine input value;
    require
      (Incremental.get engine downstream = 10 + (value mod 2))
      "incremental differs from fresh result"
  done;
  print_endline
    "incremental: dependency changes, backdating, branches, errors, cycles, \
     and owners passed"
