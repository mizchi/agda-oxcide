type workload = { name : string; run : int -> int; results : int array }

let variants = 4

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
    { name = "scan_scalar_" ^ scenario; run = scan_scalar inputs; results };
    { name = "scan_swar_" ^ scenario; run = scan_swar inputs; results };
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
    { name = "source_equal"; run = source_equal inputs; results };
    { name = "source_copy"; run = source_copy inputs; results };
  ]

let workloads () =
  List.concat_map scans
    [
      ("early", fun index -> index + 1);
      ("late", fun index -> scan_size - index - 1);
      ("miss", fun _ -> scan_size);
    ]
  @ sources ()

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

let measure iterations sample workload =
  let cpu_start = Sys.time () in
  let wall_start = now_ns () in
  let before = Gc.allocated_bytes () in
  let checksum = workload.run iterations in
  let allocated = Gc.allocated_bytes () -. before in
  let wall_ns = Int64.sub (now_ns ()) wall_start in
  let cpu_ns = (Sys.time () -. cpu_start) *. 1e9 in
  check_checksum workload iterations checksum;
  Printf.printf "%s,%d,%d,%Ld,%.0f,%.0f,%.6f,%d\n%!" workload.name sample
    iterations wall_ns cpu_ns allocated
    (allocated /. float_of_int iterations)
    checksum

let benchmark ~iterations ~warmup ~runs selected =
  List.iter
    (fun workload ->
      for _ = 1 to warmup do
        check_checksum workload iterations (workload.run iterations)
      done)
    selected;
  print_endline
    "workload,sample,iterations,wall_ns,cpu_ns,allocated_bytes,bytes_per_op,checksum";
  for sample = 1 to runs do
    List.iter (measure iterations sample) selected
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

let usage = "Usage: performance <list|bench|profile> [WORKLOAD] [OPTIONS]"

let positive label target value =
  if value <= 0 then raise (Arg.Bad (label ^ " must be positive"));
  target := value

type mode = Benchmark | Profile

let parse_and_run mode =
  let iterations =
    ref (match mode with Benchmark -> 20_000 | Profile -> 100_000)
  in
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
      Arg.Int (positive "iterations" iterations),
      " Operations per batch" )
    ::
    (match mode with
    | Benchmark ->
        [
          ( "--runs",
            Arg.Int (positive "runs" runs),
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
  let all = workloads () in
  let find name =
    match List.find_opt (fun workload -> workload.name = name) all with
    | Some workload -> workload
    | None -> raise (Arg.Bad ("unknown workload: " ^ name))
  in
  match mode with
  | Benchmark ->
      let selected =
        match !name with None -> all | Some name -> [ find name ]
      in
      benchmark ~iterations:!iterations ~warmup:!warmup ~runs:!runs selected
  | Profile ->
      let name =
        match !name with
        | Some name -> name
        | None ->
            raise (Arg.Bad "profile requires a workload from performance list")
      in
      profile ~iterations:!iterations ~sampling_rate:!sampling_rate (find name)

let () =
  try
    match Array.to_list Sys.argv with
    | [ _; "--help" ] -> print_endline usage
    | [ _; "list" ] ->
        List.iter (fun workload -> print_endline workload.name) (workloads ())
    | _ :: "bench" :: _ -> parse_and_run Benchmark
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
