open Test_support

let unwrap = function
  | Some value -> value
  | None -> fail "expected a tree view"

type example = {
  store : Tree.store;
  source : Source.t;
  name : Tree.green;
  unicode : Tree.green;
  children : Tree.green array;
  tree : Tree.green;
}

let example () =
  let store = Tree.create_store ~capacity:128 in
  let source = Source.of_string "a --x\r\nλ" in
  let token kind start length = Tree.token store kind source ~start ~length in
  let name = token Tree.Text 0 1 in
  let space = token Tree.Space 1 1 in
  let comment = token Tree.Comment 2 3 in
  let newline = token Tree.Space 5 2 in
  let unicode = token Tree.Text 7 2 in
  let group = Tree.node store Tree.Group [| comment; newline |] in
  let children = [| name; space; group; unicode |] in
  let tree = Tree.node store Tree.Root children in
  { store; source; name; unicode; children; tree }

let reconstruction_preserves_bytes_and_owns_child_arrays () =
  let example = example () in
  example.children.(0) <- example.unicode;
  equal_string
    ~expected:(Source.text example.source)
    (Tree.to_string example.tree);
  equal_int ~expected:(Source.length example.source) (Tree.width example.tree)

let red_views_retain_origins_and_query_context () =
  let root = Tree.root (example ()).tree in
  let comment =
    Tree.Query.find_first (Tree.Query.kind_is Tree.Comment) root |> unwrap
  in
  equal_int ~expected:2 (Tree.offset comment);
  equal_int ~expected:5 (Tree.end_offset comment);
  require (Tree.token_text comment = Some "--x") "comment spelling changed";
  equal_int ~expected:2
    (Tree.Query.ancestors (fun count _ -> count + 1) 0 comment);
  equal_int ~expected:7 (Tree.Query.fold (fun count _ -> count + 1) 0 root);
  let selected =
    Tree.Query.both
      (Tree.Query.kind_is Tree.Comment)
      (Tree.Query.within ~start:2 ~length:3)
  in
  require
    (Option.is_some (Tree.Query.find_first selected root))
    "composed query missed the comment";
  require
    (not (Tree.Query.within ~start:1 ~length:max_int comment))
    "overflowing query range matched"

let every_source_byte_has_one_half_open_leaf_range () =
  let example = example () in
  let root = Tree.root example.tree in
  for position = 0 to Source.length example.source - 1 do
    let leaf = Tree.Query.at_byte position root |> unwrap in
    require
      (Tree.offset leaf <= position && position < Tree.end_offset leaf)
      "the selected leaf does not own the byte"
  done;
  require (Tree.Query.at_byte (-1) root = None) "a negative byte has an owner";
  require
    (Tree.Query.at_byte (Source.length example.source) root = None)
    "EOF has an owner"

let green_reuse_depends_on_bytes_and_kind () =
  let example = example () in
  let moved = Source.of_string "xxa" in
  same example.name
    (Tree.token example.store Tree.Text moved ~start:2 ~length:1);
  require
    (not
       (Tree.same example.name
          (Tree.token example.store Tree.Comment moved ~start:2 ~length:1)))
    "different kinds shared a green token"

let repeated_green_nodes_have_distinct_red_offsets () =
  let example = example () in
  let root =
    Tree.node example.store Tree.Group [| example.name; example.name |]
    |> Tree.root
  in
  equal_int ~expected:0 (Tree.offset (Tree.child root 0 |> unwrap));
  equal_int ~expected:1 (Tree.offset (Tree.child root 1 |> unwrap))

let zero_width_recovery_preserves_byte_lookup () =
  let example = example () in
  let empty = Tree.node example.store Tree.Error [||] in
  let tree =
    Tree.node example.store Tree.Root
      [| empty; example.name; empty; example.unicode; empty |]
  in
  equal_string ~expected:"aλ" (Tree.to_string tree);
  for position = 0 to 2 do
    require
      (Option.is_some (Tree.Query.at_byte position (Tree.root tree)))
      "a recovery node obscured a source byte"
  done

let invalid_ranges_capacities_and_owners_are_rejected () =
  let example = example () in
  List.iter
    (fun (start, length) ->
      invalid_argument (fun () ->
          ignore
            (Tree.token example.store Tree.Text example.source ~start ~length)))
    [ (0, 0); (-1, 1); (0, -1); (1, max_int); (max_int, 1) ];
  invalid_argument (fun () -> ignore (Tree.create_store ~capacity:(-1)));
  let other = Tree.create_store ~capacity:0 in
  invalid_argument (fun () ->
      ignore (Tree.node other Tree.Root [| example.name |]))

let cache_capacity_does_not_limit_byte_preservation () =
  let store = Tree.create_store ~capacity:1 in
  for code = 0 to 255 do
    let spelling = String.make 1 (Char.chr code) in
    let token =
      Tree.token store Tree.Text (Source.of_string spelling) ~start:0 ~length:1
    in
    equal_string ~expected:spelling (Tree.to_string token)
  done;
  equal_int ~expected:1 (Tree.cached_nodes store)

let deep_queries_do_not_use_the_native_call_stack () =
  let example = example () in
  let deep = ref example.name in
  for _ = 1 to 20000 do
    deep := Tree.node example.store Tree.Group [| !deep |]
  done;
  let root = Tree.root !deep in
  equal_string ~expected:"a" (Tree.to_string !deep);
  equal_int ~expected:20001 (Tree.Query.fold (fun count _ -> count + 1) 0 root);
  require (Option.is_some (Tree.Query.at_byte 0 root)) "deep byte lookup failed";
  require
    (Tree.Query.find_first (Tree.Query.kind_is Tree.Comment) root = None)
    "a missing kind matched"

let missing_children_have_no_view () =
  let root = Tree.root (example ()).tree in
  List.iter
    (fun index ->
      require (Tree.child root index = None) "an invalid child index has a view")
    [ -1; max_int ]

let () =
  run "tree"
    [
      case "reconstruction preserves bytes and owns child arrays"
        reconstruction_preserves_bytes_and_owns_child_arrays;
      case "red views retain origins and query context"
        red_views_retain_origins_and_query_context;
      case "every source byte belongs to a half-open leaf range"
        every_source_byte_has_one_half_open_leaf_range;
      case "green reuse depends on bytes and kind"
        green_reuse_depends_on_bytes_and_kind;
      case "repeated green nodes have distinct red offsets"
        repeated_green_nodes_have_distinct_red_offsets;
      case "zero-width recovery preserves byte lookup"
        zero_width_recovery_preserves_byte_lookup;
      case "invalid ranges, capacities, and owners are rejected"
        invalid_ranges_capacities_and_owners_are_rejected;
      case "cache capacity preserves uncached spellings"
        cache_capacity_does_not_limit_byte_preservation;
      case "20,000 nested groups avoid the native call stack"
        deep_queries_do_not_use_the_native_call_stack;
      case "missing children have no view" missing_children_have_no_view;
    ]
