(* Developer orchestration only. None of these processes are part of agx's
   compiler pipeline or distributed runtime. Arguments never pass through a shell. *)

exception Failed of string

let fail message = raise (Failed message)
let log_number = ref 0

let rec make_directory path =
  if path <> "." && not (Sys.file_exists path) then (
    make_directory (Filename.dirname path);
    Unix.mkdir path 0o755)

let read_file path = In_channel.with_open_bin path In_channel.input_all

let run_status arguments =
  incr log_number;
  let directory = Printf.sprintf ".tools/check_logs/%d" (Unix.getpid ()) in
  make_directory directory;
  let path = Printf.sprintf "%s/command_%04d.log" directory !log_number in
  let descriptor =
    Unix.openfile path [ Unix.O_WRONLY; Unix.O_CREAT; Unix.O_TRUNC ] 0o600
  in
  let process =
    Fun.protect
      ~finally:(fun () -> Unix.close descriptor)
      (fun () ->
        Unix.create_process arguments.(0) arguments Unix.stdin descriptor
          descriptor)
  in
  let _, status = Unix.waitpid [] process in
  (status, path)

let run ?(expected = 0) arguments =
  let status, path = run_status (Array.of_list arguments) in
  let output = read_file path in
  match status with
  | Unix.WEXITED code when code = expected -> output
  | _ ->
      let tail = max 0 (String.length output - 8000) in
      fail
        (Printf.sprintf "%s failed; expected exit %d; full log: %s\n%s"
           (String.concat " " arguments)
           expected path
           (String.sub output tail (String.length output - tail)))

let lines text =
  String.split_on_char '\n' text |> List.filter (fun line -> line <> "")

let contains text fragment =
  let size = String.length fragment in
  let rec search position =
    position + size <= String.length text
    && (String.sub text position size = fragment || search (position + 1))
  in
  search 0

let manifest = "tests/_fixtures/manifest.json"
let jq expression = lines (run [ "jq"; "-r"; expression; manifest ])

type fixture = {
  name : string;
  path : string;
  revision : string;
  oracle : string;
  entrypoints : string list;
  includes : string list;
  flags : string list;
  notices : (string * string) list;
}

let fixtures_from_manifest () =
  ignore
    (run [ "jq"; "-e"; ".schema == 1 and (.fixtures | length > 0)"; manifest ]);
  let count =
    int_of_string
      (run [ "jq"; "-r"; ".fixtures | length"; manifest ] |> String.trim)
  in
  List.init count (fun index ->
      let prefix = Printf.sprintf ".fixtures[%d]" index in
      let fields suffix = jq (prefix ^ suffix) in
      let field suffix =
        match fields suffix with
        | [ value ] -> value
        | _ -> fail ("invalid fixture field: " ^ prefix ^ suffix)
      in
      let notices =
        fields ".notices | to_entries[] | [.key, .value] | @tsv"
        |> List.map (fun row ->
               match String.split_on_char '\t' row with
               | [ path; hash ] -> (path, hash)
               | _ -> fail "invalid notice entry")
      in
      {
        name = field ".name";
        path = field ".path";
        revision = field ".revision";
        oracle = field ".oracle_version";
        entrypoints = fields ".entrypoints[]";
        includes = fields ".include[]";
        flags = fields ".flags[]? // empty";
        notices;
      })

let rec files path =
  if Sys.is_directory path then
    Sys.readdir path |> Array.to_list |> List.sort String.compare
    |> List.concat_map (fun name ->
           if List.mem name [ ".git"; "_build"; "__pycache__" ] then []
           else files (Filename.concat path name))
  else [ path ]

let with_extension extension path = Filename.remove_extension path ^ extension
let suffix extension path = Filename.check_suffix path extension

let implementation_roots =
  [ "lib"; "syntax"; "semantics"; "services"; "apps"; "backends"; "tools" ]
  |> List.filter Sys.file_exists

let check_fixtures () =
  List.iter
    (fun fixture ->
      let git arguments =
        run ([ "git"; "-C"; fixture.path ] @ arguments) |> String.trim
      in
      if git [ "rev-parse"; "HEAD" ] <> fixture.revision then
        fail ("fixture revision: " ^ fixture.name);
      let gitlink = run [ "git"; "ls-files"; "--stage"; "--"; fixture.path ] in
      if
        not
          (String.starts_with
             ~prefix:("160000 " ^ fixture.revision ^ " ")
             gitlink)
      then fail ("fixture gitlink: " ^ fixture.name);
      if git [ "diff"; "HEAD"; "--" ] <> "" then
        fail ("modified fixture: " ^ fixture.name);
      if git [ "ls-files"; "--others"; "--exclude-standard" ] <> "" then
        fail ("untracked fixture input: " ^ fixture.name);
      List.iter
        (fun (notice, hash) ->
          let output =
            run [ "sha256sum"; Filename.concat fixture.path notice ]
          in
          if not (String.starts_with ~prefix:(hash ^ " ") output) then
            fail ("fixture notice changed: " ^ notice))
        fixture.notices;
      List.iter
        (fun entrypoint ->
          if not (Sys.file_exists (Filename.concat fixture.path entrypoint))
          then fail ("missing entrypoint: " ^ entrypoint))
        fixture.entrypoints;
      files fixture.path
      |> List.filter (suffix ".agda")
      |> List.iter (fun source ->
             if contains (read_file source) "SPDX-License-Identifier:" then
               let relative =
                 String.sub source
                   (String.length fixture.path + 1)
                   (String.length source - String.length fixture.path - 1)
               in
               if not (List.mem_assoc relative fixture.notices) then
                 fail ("unreviewed file-level license: " ^ source));
      Printf.printf "fixtures: %s revision and notices verified\n%!"
        fixture.name)
    (fixtures_from_manifest ())

let check_proofs agda =
  let implementations =
    List.concat_map files implementation_roots
    |> List.filter (fun path ->
           suffix ".ml" path && not (suffix "_test.ml" path))
  in
  if implementations = [] then fail "no implementations discovered";
  List.iter
    (fun implementation ->
      let specification = with_extension ".agda" implementation in
      if not (Sys.file_exists specification) then
        fail ("missing colocated proof: " ^ implementation);
      let basename =
        Filename.remove_extension (Filename.basename implementation)
      in
      let adjacent name =
        Filename.concat (Filename.dirname implementation) name
      in
      if
        (not (Sys.file_exists (adjacent (basename ^ "_test.ml"))))
        && not (Sys.file_exists (adjacent (basename ^ "_test.sh")))
      then fail ("missing module tests: " ^ implementation);
      if not (contains (read_file specification) "--safe") then
        fail ("specification does not declare --safe: " ^ specification);
      print_string
        (run
           [
             agda;
             "--no-libraries";
             "--ignore-interfaces";
             "--safe";
             "--without-K";
             "-i";
             Filename.dirname specification;
             specification;
           ]);
      flush stdout)
    implementations;
  Printf.printf
    "proofs: %d safe specifications checked; refinement claims remain scoped\n\
     %!"
    (List.length implementations)

let check_native () =
  if not (contains (run [ "ocamlopt"; "-help" ]) "-extension-universe") then
    fail "native checks require OxCaml. Run just setup and just test.";
  Printf.printf "OxCaml %s%!" (run [ "ocamlopt"; "-version" ]);
  print_string (run [ "dune"; "build"; "@all" ]);
  print_string (run [ "dune"; "runtest"; "--force" ]);
  print_string (run [ "sh"; "tools/check_test.sh"; Sys.executable_name ]);
  flush stdout

let check_oracle agda =
  let version = String.trim (run [ agda; "--numeric-version" ]) in
  List.iter
    (fun fixture ->
      if version <> fixture.oracle then
        fail ("oracle version mismatch for " ^ fixture.name);
      let includes =
        List.concat_map (fun path -> [ "-i"; path ]) fixture.includes
      in
      List.iter
        (fun entrypoint ->
          let target = Filename.concat fixture.path entrypoint in
          ignore
            (run
               ([ agda; "--no-libraries" ] @ fixture.flags @ includes
              @ [ target ]));
          Printf.printf
            "oracle: %s accepted (not an agx compatibility result)\n%!" target)
        fixture.entrypoints)
    (fixtures_from_manifest ());
  let owned = "tests/_fixtures/owned" in
  ignore (run [ agda; "--no-libraries"; "-i"; owned; owned ^ "/identity.agda" ]);
  let rejected =
    run ~expected:42
      [ agda; "--no-libraries"; "-i"; owned; owned ^ "/wrong_type.agda" ]
  in
  if not (contains rejected "Bool !=< Nat") then
    fail "unexpected negative fixture failure";
  print_endline
    "oracle: owned identity accepted; wrong_type rejected for the expected \
     reason"

let check_naming () =
  let valid name =
    name <> ""
    && String.for_all
         (function 'a' .. 'z' | '0' .. '9' | '_' | '.' -> true | _ -> false)
         name
  in
  List.concat_map files (implementation_roots @ [ "tests"; "docs" ])
  |> List.iter (fun path ->
         if not (String.starts_with ~prefix:"tests/_fixtures/git/" path) then
           let name = Filename.basename path in
           if
             (not (List.mem name [ "README.md"; "dune"; "dune-project" ]))
             && (not (suffix ".agdai" name))
             && not (valid name)
           then fail ("unaligned filename: " ^ path));
  print_endline "naming: authored filenames aligned"

type sexp = Atom of string | Group of sexp list

let parse_sexp text =
  let position = ref 0 in
  let size = String.length text in
  let rec whitespace () =
    if !position < size then
      match text.[!position] with
      | ' ' | '\t' | '\n' | '\r' ->
          incr position;
          whitespace ()
      | ';' ->
          while !position < size && text.[!position] <> '\n' do
            incr position
          done;
          whitespace ()
      | _ -> ()
  and value () =
    whitespace ();
    if !position = size then fail "incomplete dependency report";
    match text.[!position] with
    | '(' ->
        incr position;
        group []
    | ')' -> fail "unexpected closing parenthesis in dependency report"
    | '"' ->
        incr position;
        let output = Buffer.create 32 in
        let finished = ref false in
        while not !finished do
          if !position = size then fail "unterminated dependency atom";
          let byte = text.[!position] in
          incr position;
          if byte = '"' then finished := true
          else if byte = '\\' then (
            if !position = size then fail "incomplete dependency escape";
            Buffer.add_char output text.[!position];
            incr position)
          else Buffer.add_char output byte
        done;
        Atom (Buffer.contents output)
    | _ ->
        let start = !position in
        while
          !position < size
          && not
               (List.mem text.[!position]
                  [ '('; ')'; ';'; ' '; '\t'; '\n'; '\r' ])
        do
          incr position
        done;
        Atom (String.sub text start (!position - start))
  and group reversed =
    whitespace ();
    if !position = size then fail "unclosed dependency group";
    if text.[!position] = ')' then (
      incr position;
      Group (List.rev reversed))
    else
      let next = value () in
      group (next :: reversed)
  in
  let result = value () in
  whitespace ();
  if !position <> size then fail "trailing dependency report data";
  result

let check_dependencies () =
  let public_names = ref [] in
  let rec libraries = function
    | Group (Atom "library" :: fields) ->
        List.iter
          (function
            | Group [ Atom "public_name"; Atom name ] ->
                public_names := name :: !public_names
            | _ -> ())
          fields
    | Group children -> List.iter libraries children
    | Atom _ -> ()
  in
  List.concat_map files implementation_roots
  |> List.filter (fun path -> Filename.basename path = "dune")
  |> List.iter (fun path -> libraries (parse_sexp ("(" ^ read_file path ^ ")")));
  let report = run [ "dune"; "describe"; "external-lib-deps" ] |> parse_sexp in
  let seen = ref 0 in
  let rec inspect = function
    | Group [ Atom "external_deps"; Group dependencies ] ->
        incr seen;
        List.iter
          (function
            | Group [ Atom name; Atom "required" ]
              when name = "unix" || name = "runtime_events"
                   || List.mem name !public_names ->
                ()
            | Group (Atom name :: _) ->
                fail ("forbidden external OCaml dependency: " ^ name)
            | _ -> fail "invalid external dependency entry")
          dependencies
    | Group (Atom "external_deps" :: _) ->
        fail "invalid external dependency report"
    | Group children -> List.iter inspect children
    | Atom _ -> ()
  in
  inspect report;
  if !seen = 0 then
    fail "dependency report contained no dependency declarations";
  print_endline
    "dependencies: only bundled runtime libraries and repository-owned OCaml \
     libraries"

let usage =
  "Usage: tools/check.sh \
   <all|native|proofs|fixtures|oracle|naming|dependencies> [--agda PATH]"

let main () =
  let action, agda =
    match Array.to_list Sys.argv with
    | [ _; action ] -> (action, "agda")
    | [ _; action; "--agda"; path ] -> (action, path)
    | _ -> ("invalid", "agda")
  in
  match action with
  | "--help" | "help" ->
      print_endline usage;
      0
  | "all" ->
      check_naming ();
      check_dependencies ();
      check_fixtures ();
      check_proofs agda;
      check_native ();
      0
  | "native" ->
      check_native ();
      0
  | "proofs" ->
      check_proofs agda;
      0
  | "fixtures" ->
      check_fixtures ();
      0
  | "oracle" ->
      check_oracle agda;
      0
  | "naming" ->
      check_naming ();
      0
  | "dependencies" ->
      check_dependencies ();
      0
  | _ ->
      prerr_endline usage;
      2

let () =
  let code =
    try main () with
    | Failed message | Sys_error message ->
        prerr_endline ("check failed: " ^ message);
        1
    | Unix.Unix_error (error, operation, path) ->
        Printf.eprintf "check failed: %s %s: %s\n" operation path
          (Unix.error_message error);
        1
  in
  exit code
