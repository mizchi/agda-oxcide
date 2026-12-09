open Test_support

let valid = "id : (A : Set) → A → A\nid A x = x\n"
let goal = "id : (A : Set) → A → A\nid A x = ?\n"

let open_ workspace uri text =
  Workspace.open_document workspace ~uri ~version:1 (Source.of_string text)

let queries_share_tokens_and_noop_changes_reuse_results () =
  let workspace = Workspace.create () in
  let document = open_ workspace "file:///identity.agda" valid in
  let checked = Result.get_ok (Workspace.check document) in
  let tokens = Result.get_ok (Workspace.tokens document) in
  same tokens (Surface.tokens (Check.syntax checked));
  ignore (Result.get_ok (Workspace.format document));
  ignore (Result.get_ok (Workspace.lint document));
  let before = Workspace.statistics document in
  equal_int ~expected:1 before.scans;
  equal_int ~expected:1 before.parses;
  Workspace.change workspace document ~version:2
    (Source.of_string (String.concat "" [ valid; "" ]));
  same checked (Result.get_ok (Workspace.check document));
  equal_int ~expected:2 (Workspace.version document);
  equal_int ~expected:1 (Workspace.statistics document).checks

let unrelated_documents_do_not_invalidate_each_other () =
  let workspace = Workspace.create () in
  let first = open_ workspace "file:///first.agda" valid in
  let second = open_ workspace "file:///second.agda" valid in
  let checked = Result.get_ok (Workspace.check first) in
  Workspace.change workspace second ~version:2 (Source.of_string goal);
  same checked (Result.get_ok (Workspace.check first));
  equal_int ~expected:1 (Workspace.statistics first).scans;
  equal_int ~expected:1 (Workspace.statistics first).checks

let invalid_changes_never_return_old_success () =
  let workspace = Workspace.create () in
  let document = open_ workspace "file:///identity.agda" valid in
  ignore (Result.get_ok (Workspace.check document));
  Workspace.change workspace document ~version:2 (Source.of_string goal);
  require (Result.is_error (Workspace.check document)) "returned stale success";
  let proof = Result.get_ok (Workspace.prove document) in
  equal_int ~expected:1 (List.length proof.solutions);
  let syntax = Result.get_ok (Workspace.surface document) in
  same syntax (Check.syntax proof.checked);
  Workspace.change workspace document ~version:3 (Source.of_string "\xff");
  require (Result.is_error (Workspace.check document)) "invalid bytes checked";
  require
    (Result.is_error (Workspace.format document))
    "invalid bytes formatted";
  Workspace.change workspace document ~version:4 (Source.of_string valid);
  equal_int ~expected:1
    (Check.declarations (Result.get_ok (Workspace.check document)))

let rejected_versions_and_sizes_preserve_the_previous_snapshot () =
  let workspace = Workspace.create ~max_source_bytes:(String.length valid) () in
  let document = open_ workspace "file:///identity.agda" valid in
  raises ~expected:"stale version"
    ~matches:(function Workspace.Stale_version -> true | _ -> false)
    (fun () ->
      Workspace.change workspace document ~version:1 (Source.of_string ""));
  raises ~expected:"source limit"
    ~matches:(function
      | Workspace.Resource_exhausted Workspace.Source_bytes -> true | _ -> false)
    (fun () ->
      Workspace.change workspace document ~version:2
        (Source.of_string (valid ^ " ")));
  equal_int ~expected:1 (Workspace.version document);
  equal_string ~expected:valid (Source.text (Workspace.source document))

let close_reopen_and_unknown_queries_have_bounded_identity () =
  let workspace = Workspace.create ~max_documents:1 ~max_uris:1 () in
  for index = 1 to 100 do
    require
      (Workspace.find workspace ~uri:("file:///missing" ^ string_of_int index)
      = None)
      "unknown lookup created a document"
  done;
  let document = open_ workspace "file:///identity.agda" valid in
  Workspace.close workspace document;
  raises ~expected:"closed handle"
    ~matches:(function Workspace.Closed_document -> true | _ -> false)
    (fun () -> ignore (Workspace.check document));
  let reopened = open_ workspace "file:///identity.agda" goal in
  equal_int ~expected:1 (Workspace.version reopened);
  require
    (Result.is_error (Workspace.check reopened))
    "reopening reused stale success";
  Workspace.close workspace reopened;
  raises ~expected:"lifetime URI cap"
    ~matches:(function
      | Workspace.Resource_exhausted Workspace.Uri_identities -> true
      | _ -> false)
    (fun () -> ignore (open_ workspace "file:///other.agda" valid))

let ownership_total_bytes_and_positions_are_checked () =
  let workspace = Workspace.create ~max_total_bytes:(String.length valid) () in
  let document = open_ workspace "file:///identity.agda" valid in
  raises ~expected:"aggregate byte cap"
    ~matches:(function
      | Workspace.Resource_exhausted Workspace.Total_bytes -> true | _ -> false)
    (fun () -> ignore (open_ workspace "file:///other.agda" "x"));
  invalid_argument (fun () -> Workspace.close (Workspace.create ()) document);
  Workspace.change workspace document ~version:2 (Source.of_string "-- 😀\n");
  let point = Text_index.position (Workspace.positions document) ~offset:7 in
  equal_int ~expected:5 point.#character;
  equal_int ~expected:0 point.#line

let () =
  run "workspace"
    [
      case "queries share tokens and no-op changes reuse results"
        queries_share_tokens_and_noop_changes_reuse_results;
      case "unrelated documents do not invalidate one another"
        unrelated_documents_do_not_invalidate_each_other;
      case "invalid changes never return old success"
        invalid_changes_never_return_old_success;
      case "rejected versions and sizes preserve snapshots"
        rejected_versions_and_sizes_preserve_the_previous_snapshot;
      case "close, reopen, and unknown queries bound identity"
        close_reopen_and_unknown_queries_have_bounded_identity;
      case "ownership, total bytes, and UTF-16 positions are checked"
        ownership_total_bytes_and_positions_are_checked;
    ]
