open Agx_core

let require condition message = if not condition then failwith message
let unwrap = function Some value -> value | None -> failwith "missing view"

let rejects action =
  try
    action ();
    false
  with Invalid_argument _ -> true

let () =
  let store = Tree.create_store ~capacity:128 in
  let source = Source.of_string "a --x\r\nλ" in
  let make kind start length = Tree.token store kind source ~start ~length in
  let name = make Tree.Text 0 1 in
  let space = make Tree.Space 1 1 in
  let comment = make Tree.Comment 2 3 in
  let newline = make Tree.Space 5 2 in
  let unicode = make Tree.Text 7 2 in
  let group = Tree.node store Tree.Group [| comment; newline |] in
  let children = [| name; space; group; unicode |] in
  let tree = Tree.node store Tree.Root children in
  children.(0) <- unicode;
  require
    (Tree.to_string tree = Source.text source)
    "lossless reconstruction or aliased child array";
  require (Tree.width tree = Source.length source) "cached width";
  let root = Tree.root tree in
  let comment_view =
    Tree.Query.find_first (Tree.Query.kind_is Tree.Comment) root |> unwrap
  in
  require
    (Tree.offset comment_view = 2 && Tree.end_offset comment_view = 5)
    "red range";
  require (Tree.token_text comment_view = Some "--x") "zero-copy token origin";
  require
    (Tree.Query.ancestors (fun count _ -> count + 1) 0 comment_view = 2)
    "ancestor chain";
  require
    (Tree.Query.fold (fun count _ -> count + 1) 0 root = 7)
    "preorder traversal";
  let selected =
    Tree.Query.both
      (Tree.Query.kind_is Tree.Comment)
      (Tree.Query.within ~start:2 ~length:3)
  in
  require
    (Option.is_some (Tree.Query.find_first selected root))
    "composed query";
  require
    (not (Tree.Query.within ~start:1 ~length:max_int comment_view))
    "range overflow";
  for position = 0 to Source.length source - 1 do
    let leaf = Tree.Query.at_byte position root |> unwrap in
    require
      (Tree.offset leaf <= position && position < Tree.end_offset leaf)
      "byte ownership"
  done;
  require (Tree.Query.at_byte (-1) root = None) "negative offset";
  require
    (Tree.Query.at_byte (Source.length source) root = None)
    "EOF ownership";
  let moved = Source.of_string "xxa" in
  let same_name = Tree.token store Tree.Text moved ~start:2 ~length:1 in
  require (Tree.same name same_name) "position-independent green reuse";
  let other_name = Tree.token store Tree.Comment moved ~start:2 ~length:1 in
  require (not (Tree.same name other_name)) "kind-sensitive interning";
  let repeated = Tree.node store Tree.Group [| name; name |] |> Tree.root in
  require
    (Tree.offset (Tree.child repeated 0 |> unwrap) = 0
    && Tree.offset (Tree.child repeated 1 |> unwrap) = 1)
    "repeated green red offsets";
  let empty = Tree.node store Tree.Error [||] in
  let with_recovery =
    Tree.node store Tree.Root [| empty; name; empty; unicode; empty |]
  in
  require (Tree.to_string with_recovery = "aλ") "zero-width recovery";
  for position = 0 to 2 do
    require
      (Option.is_some (Tree.Query.at_byte position (Tree.root with_recovery)))
      "recovery confused byte lookup"
  done;
  require
    (rejects (fun () -> ignore (make Tree.Text 0 0)))
    "empty token accepted";
  require
    (rejects (fun () -> ignore (make Tree.Text 1 max_int)))
    "overflowing token range";
  require
    (rejects (fun () -> ignore (Tree.create_store ~capacity:(-1))))
    "negative cache capacity";
  let other_store = Tree.create_store ~capacity:0 in
  require
    (rejects (fun () -> ignore (Tree.node other_store Tree.Root [| name |])))
    "mixed store owners";
  let bounded = Tree.create_store ~capacity:1 in
  for code = 0 to 255 do
    ignore
      (Tree.token bounded Tree.Text
         (Source.of_string (String.make 1 (Char.chr code)))
         ~start:0 ~length:1)
  done;
  require (Tree.cached_nodes bounded = 1) "cache budget exceeded";
  let deep = ref name in
  for _ = 1 to 20000 do
    deep := Tree.node store Tree.Group [| !deep |]
  done;
  require (Tree.to_string !deep = "a") "deep reconstruction";
  require
    (Tree.Query.fold (fun count _ -> count + 1) 0 (Tree.root !deep) = 20001)
    "deep query traversal";
  require
    (Option.is_some (Tree.Query.at_byte 0 (Tree.root !deep)))
    "deep byte lookup";
  require
    (Tree.Query.find_first (Tree.Query.kind_is Tree.Comment) (Tree.root !deep)
    = None)
    "missing query result";
  require
    (Tree.child root (-1) = None && Tree.child root max_int = None)
    "invalid child index";
  print_endline
    "syntax: reconstruction, sharing, queries, bounds, and depth passed"
