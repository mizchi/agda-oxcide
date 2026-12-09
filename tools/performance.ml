type document_work = {
  statistics : unit -> Workspace.statistics;
  expect_reuse : bool;
}

type workload = {
  name : string;
  run : int -> int;
  results : int array;
  document_work : document_work option;
}

let variants = 4
let workload name run results = { name; run; results; document_work = None }

let[@inline always] repeat operation inputs iterations =
  let checksum = ref 0 in
  for index = 0 to iterations - 1 do
    checksum := !checksum + operation inputs.(index mod variants)
  done;
  !checksum

let scan_size = 1024
let needle = '\n'

let[@zero_alloc] scan_scalar inputs iterations =
  repeat
    (fun text -> Byte_scan.scalar text needle ~start:0 ~length:scan_size)
    inputs iterations

let[@zero_alloc] scan_swar inputs iterations =
  repeat
    (fun text -> Byte_scan.swar text needle ~start:0 ~length:scan_size)
    inputs iterations

let scans (scenario, position) =
  let results = Array.init variants position in
  let inputs =
    Array.mapi
      (fun variant offset ->
        String.init scan_size (fun index ->
            if index = offset then needle
            else Char.chr (32 + (((index * 17) + variant) mod 95))))
      results
  in
  [
    workload ("scan_scalar_" ^ scenario) (scan_scalar inputs) results;
    workload ("scan_swar_" ^ scenario) (scan_swar inputs) results;
  ]

type source_input = { source : Source.t; start : int; expected : string }

let source_length = 32

let[@zero_alloc] source_equal inputs iterations =
  repeat
    (fun input ->
      Bool.to_int
        (Source.equal_slice input.source ~start:input.start
           (Source.of_string input.expected)
           ~other_start:0 ~length:source_length))
    inputs iterations

(* Keep the allocation in this control even if the comparison is specialized. *)
let[@inline never] copy_slice source start =
  Source.slice source ~start ~length:source_length

let source_copy inputs iterations =
  repeat
    (fun input ->
      match copy_slice input.source input.start with
      | Some text -> Bool.to_int (String.equal text input.expected)
      | None -> failwith "invalid benchmark slice")
    inputs iterations

let sources () =
  let results = Array.init variants (fun index -> 1 - (index land 1)) in
  let inputs =
    Array.mapi
      (fun variant matches ->
        let expected = String.make source_length (Char.chr (97 + variant)) in
        let start = variant + 1 in
        let text = Bytes.of_string (String.make start '#' ^ expected ^ "!") in
        if matches = 0 then Bytes.set text (start + source_length - 1) '!';
        { source = Source.of_string (Bytes.to_string text); start; expected })
      results
  in
  [
    workload "source_equal" (source_equal inputs) results;
    workload "source_copy" (source_copy inputs) results;
  ]

let checked = function
  | Ok result -> result
  | Error (diagnostic : Check.diagnostic) ->
      failwith
        (Printf.sprintf "fixture at %d:%d: %s" diagnostic.line diagnostic.column
           diagnostic.message)

let checked_declarations result = Check.declarations (checked result)

let checking_sources level =
  Array.init variants (fun variant ->
      Source.of_string
        (List.init (variant + 1) (fun index ->
             Printf.sprintf "U%d : Set%s\nU%d = Set%s\n" index
               (if level = 0 then "₁" else "₂")
               index
               (if level = 0 then "" else "₁"))
        |> String.concat ""))

type document_input = {
  workspace : Workspace.t;
  document : Workspace.document;
  original : Source.t;
  identical : Source.t;
  alternative : Source.t;
}

let checking_documents originals alternatives =
  let workspace = Workspace.create () in
  Array.mapi
    (fun variant original ->
      let document =
        Workspace.open_document workspace
          ~uri:("agx-bench:///" ^ string_of_int variant)
          ~version:1 original
      in
      ignore (checked (Workspace.check document));
      let identical =
        Source.of_string
          (String.init (Source.length original) (Source.byte original))
      in
      {
        workspace;
        document;
        original;
        identical;
        alternative = alternatives.(variant);
      })
    originals

let checking () =
  let originals = checking_sources 0 in
  let alternatives = checking_sources 1 in
  let results = Array.init variants (fun variant -> variant + 1) in
  let cached = checking_documents originals alternatives in
  let noop = checking_documents originals alternatives in
  let changed = checking_documents originals alternatives in
  let update input source =
    Workspace.change input.workspace input.document
      ~version:(Workspace.version input.document + 1)
      source;
    checked_declarations (Workspace.check input.document)
  in
  [
    workload "check_fresh"
      (repeat (fun source -> checked_declarations (Check.run source)) originals)
      results;
    workload "check_cached"
      (repeat
         (fun input -> checked_declarations (Workspace.check input.document))
         cached)
      results;
    workload "check_noop_update"
      (repeat (fun input -> update input input.identical) noop)
      results;
    workload "check_changed"
      (repeat
         (fun input ->
           let source =
             if Workspace.version input.document land 1 = 1 then
               input.alternative
             else input.original
           in
           update input source)
         changed)
      results;
  ]

let workloads () =
  List.concat_map scans
    [
      ("early", fun index -> index + 1);
      ("late", fun index -> scan_size - index - 1);
      ("miss", fun _ -> scan_size);
    ]
  @ sources () @ checking ()

let fixture_declarations = 128

let agda_fixture ~edited =
  let output = Buffer.create 8192 in
  Buffer.add_string output
    "{-# OPTIONS --safe --without-K #-}\n\n\
     module dependent128 where\n\n\
     -- A chain of dependent identities α → α\n\n";
  for index = 0 to fixture_declarations - 1 do
    Printf.bprintf output "id%03d : (A : Set) → A → A\n" index;
    if index = 0 then Printf.bprintf output "id%03d A value = value\n\n" index
    else
      let predecessor =
        if edited && index = fixture_declarations - 1 then 0 else index - 1
      in
      Printf.bprintf output "id%03d A value = id%03d A value\n\n" index
        predecessor
  done;
  Buffer.contents output

let scan source =
  let tokens = checked (Check.scan source) in
  if Lexer.has_errors tokens then failwith "fixture has lexical errors";
  tokens

let sum_operations operation iterations =
  let checksum = ref 0 in
  for index = 0 to iterations - 1 do
    checksum := !checksum + operation index
  done;
  !checksum

type document_change = Warm | Noop | Edit

let workspace_workload name change source edited =
  let workspace = Workspace.create () in
  let document =
    Workspace.open_document workspace ~uri:"file:///dependent128.agda"
      ~version:0 source
  in
  ignore (checked (Workspace.check document));
  let same_bytes =
    Source.text source |> Bytes.of_string |> Bytes.to_string |> Source.of_string
  in
  let run iterations =
    let start = Workspace.version document in
    let check index =
      let version = start + index + 1 in
      let requested =
        match change with
        | Warm -> source
        | Noop -> same_bytes
        | Edit -> if version land 1 = 1 then edited else source
      in
      (match change with
      | Warm -> ()
      | Noop | Edit -> Workspace.change workspace document ~version requested);
      let result = checked (Workspace.check document) in
      (match change with
      | Warm | Noop -> ()
      | Edit ->
          let current = Check.syntax result |> Surface.tokens |> Lexer.source in
          if current != requested then
            failwith (name ^ ": checked a stale document revision"));
      Check.declarations result
    in
    sum_operations check iterations
  in
  {
    name;
    run;
    results = Array.make variants fixture_declarations;
    document_work =
      Some
        {
          statistics = (fun () -> Workspace.statistics document);
          expect_reuse = change <> Edit;
        };
  }

let agda_workloads () =
  let source = Source.of_string (agda_fixture ~edited:false) in
  let edited = Source.of_string (agda_fixture ~edited:true) in
  let tokens = scan source in
  let surface = checked (Check.parse tokens) in
  let stage name count operation =
    workload name
      (sum_operations (fun _ -> operation ()))
      (Array.make variants count)
  in
  [
    stage "agda_lex" (Lexer.count tokens) (fun () -> Lexer.count (scan source));
    stage "agda_parse" fixture_declarations (fun () ->
        List.length (Surface.declarations (checked (Check.parse tokens))));
    stage "agda_typing" fixture_declarations (fun () ->
        Check.declarations (checked (Check.from_surface surface)));
    stage "agda_check" fixture_declarations (fun () ->
        Check.declarations (checked (Check.run source)));
    workspace_workload "agda_warm" Warm source edited;
    workspace_workload "agda_noop" Noop source edited;
    workspace_workload "agda_edit" Edit source edited;
  ]

let check_checksum workload iterations actual =
  let cycle = Array.fold_left ( + ) 0 workload.results in
  let expected = ref (iterations / variants * cycle) in
  for index = 0 to (iterations mod variants) - 1 do
    expected := !expected + workload.results.(index)
  done;
  if actual <> !expected then
    failwith
      (Printf.sprintf "%s: expected checksum %d, got %d" workload.name !expected
         actual)

let now_ns () =
  Runtime_events.Timestamp.get_current () |> Runtime_events.Timestamp.to_int64

let read_work workload run =
  match workload.document_work with
  | None -> (run (), None)
  | Some work ->
      let before = work.statistics () in
      let result = run () in
      let after = work.statistics () in
      let scans = after.scans - before.scans in
      let parses = after.parses - before.parses in
      let checks = after.checks - before.checks in
      if work.expect_reuse && (scans <> 0 || parses <> 0 || checks <> 0) then
        failwith (workload.name ^ ": recomputed an unchanged document");
      (result, Some (scans, parses, checks))

let timed iterations workload () =
  let cpu_start = Sys.time () in
  let wall_start = now_ns () in
  let before = Gc.allocated_bytes () in
  let checksum = workload.run iterations in
  let allocated = Gc.allocated_bytes () -. before in
  let wall_ns = Int64.sub (now_ns ()) wall_start in
  let cpu_ns = (Sys.time () -. cpu_start) *. 1e9 in
  (checksum, wall_ns, cpu_ns, allocated)

let measure ~report_work iterations sample workload =
  let (checksum, wall_ns, cpu_ns, allocated), counters =
    read_work workload (timed iterations workload)
  in
  check_checksum workload iterations checksum;
  Printf.printf "%s,%d,%d,%Ld,%.0f,%.0f,%.6f,%d" workload.name sample iterations
    wall_ns cpu_ns allocated
    (allocated /. float_of_int iterations)
    checksum;
  (if report_work then
     match counters with
     | None -> print_string ",,,"
     | Some (scans, parses, checks) ->
         Printf.printf ",%d,%d,%d" scans parses checks);
  print_newline ()

let benchmark ~report_work ~iterations ~warmup ~runs selected =
  List.iter
    (fun workload ->
      for _ = 1 to warmup do
        check_checksum workload iterations (workload.run iterations)
      done)
    selected;
  Printf.printf
    "workload,sample,iterations,wall_ns,cpu_ns,allocated_bytes,bytes_per_op,checksum%s\n"
    (if report_work then ",scans,parses,checks" else "");
  for sample = 1 to runs do
    List.iter (measure ~report_work iterations sample) selected
  done

type heap = Minor | Major

let profile ~iterations ~sampling_rate workload =
  check_checksum workload iterations (workload.run iterations);
  Gc.full_major ();
  let sites = Hashtbl.create 16 in
  let record heap allocation =
    let key = (heap, allocation.Gc.Memprof.callstack) in
    let previous = Hashtbl.find_opt sites key |> Option.value ~default:0 in
    Hashtbl.replace sites key (previous + allocation.n_samples);
    None
  in
  let tracker =
    {
      Gc.Memprof.null_tracker with
      alloc_minor = record Minor;
      alloc_major = record Major;
    }
  in
  let finish active =
    Gc.Memprof.stop ();
    Gc.Memprof.discard active
  in
  let run () =
    let checksum = workload.run iterations in
    (* Give deferred allocation callbacks a collection before stopping. *)
    Gc.minor ();
    checksum
  in
  let active = Gc.Memprof.start ~sampling_rate ~callstack_size:16 tracker in
  let checksum =
    match run () with
    | checksum ->
        finish active;
        checksum
    | exception exn ->
        let backtrace = Printexc.get_raw_backtrace () in
        finish active;
        Printexc.raise_with_backtrace exn backtrace
  in
  check_checksum workload iterations checksum;
  let stacks =
    Hashtbl.to_seq sites |> List.of_seq
    |> List.sort (fun (_, left) (_, right) -> Int.compare right left)
  in
  let total =
    List.fold_left (fun total (_, samples) -> total + samples) 0 stacks
  in
  Printf.printf
    "profile: workload=%s iterations=%d sampling_rate=%g checksum=%d \
     word_samples=%d\n"
    workload.name iterations sampling_rate checksum total;
  List.iter
    (fun ((heap, stack), samples) ->
      let heap = match heap with Minor -> "minor" | Major -> "major" in
      let frames = Printexc.raw_backtrace_to_string stack in
      Printf.printf "heap=%s word_samples=%d\n%s" heap samples
        (if frames = "" then "  <no debug frames>\n" else frames))
    stacks

let usage =
  "Usage: performance <list|fixture|bench|bench-agda|profile> [WORKLOAD] \
   [OPTIONS]"

let positive label value =
  if value <= 0 then raise (Arg.Bad (label ^ " must be positive"));
  value

type suite = Small | Agda
type mode = Benchmark of suite | Profile

let parse_and_run mode =
  let iterations = ref None in
  let warmup = ref 2 in
  let runs = ref 7 in
  let sampling_rate = ref 0.01 in
  let name = ref None in
  let select arg =
    if Option.is_some !name then raise (Arg.Bad "expected at most one workload");
    name := Some arg
  in
  let options =
    ( "--iterations",
      Arg.Int (fun value -> iterations := Some (positive "iterations" value)),
      " Operations per batch" )
    ::
    (match mode with
    | Benchmark _ ->
        [
          ( "--runs",
            Arg.Int (fun value -> runs := positive "runs" value),
            " Number of measured batches" );
          ( "--warmup",
            Arg.Int
              (fun value ->
                if value < 0 then raise (Arg.Bad "warmup must be nonnegative");
                warmup := value),
            " Warmup batches per workload" );
        ]
    | Profile ->
        [
          ( "--sampling-rate",
            Arg.Float
              (fun value ->
                if not (value > 0. && value <= 1.) then
                  raise (Arg.Bad "sampling rate must be in (0, 1]");
                sampling_rate := value),
            " Probability of sampling an allocated heap word" );
        ])
  in
  let argv = Array.sub Sys.argv 1 (Array.length Sys.argv - 1) in
  Arg.parse_argv ~current:(ref 0) argv options select usage;
  let find all name =
    match List.find_opt (fun workload -> workload.name = name) all with
    | Some workload -> workload
    | None -> raise (Arg.Bad ("unknown workload: " ^ name))
  in
  match mode with
  | Benchmark suite ->
      let all, default =
        match suite with
        | Small -> (workloads (), 20_000)
        | Agda -> (agda_workloads (), 64)
      in
      let selected =
        match !name with None -> all | Some name -> [ find all name ]
      in
      let iterations = Option.value !iterations ~default in
      benchmark ~report_work:(suite = Agda) ~iterations ~warmup:!warmup
        ~runs:!runs selected
  | Profile ->
      let name =
        match !name with
        | Some name -> name
        | None ->
            raise (Arg.Bad "profile requires a workload from performance list")
      in
      let all, default =
        if String.starts_with ~prefix:"agda_" name then (agda_workloads (), 64)
        else (workloads (), 100_000)
      in
      let iterations = Option.value !iterations ~default in
      profile ~iterations ~sampling_rate:!sampling_rate (find all name)

let () =
  try
    match Array.to_list Sys.argv with
    | [ _; "--help" ] -> print_endline usage
    | [ _; "list" ] ->
        List.iter
          (fun workload -> print_endline workload.name)
          (workloads () @ agda_workloads ())
    | [ _; "fixture" ] -> print_string (agda_fixture ~edited:false)
    | [ _; "fixture"; "edited" ] -> print_string (agda_fixture ~edited:true)
    | _ :: "bench" :: _ -> parse_and_run (Benchmark Small)
    | _ :: "bench-agda" :: _ -> parse_and_run (Benchmark Agda)
    | _ :: "profile" :: _ -> parse_and_run Profile
    | _ -> raise (Arg.Bad usage)
  with
  | Arg.Help message -> print_string message
  | Arg.Bad message ->
      prerr_endline message;
      exit 2
  | Failure message ->
      prerr_endline ("performance: " ^ message);
      exit 1
