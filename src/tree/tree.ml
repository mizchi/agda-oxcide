type kind = Root | Group | Text | Space | Comment | Delimiter | Error

type green = {
  owner : unit ref;
  kind : kind;
  width : int;
  hash : int;
  shape : shape;
}

and shape =
  | Token of { source : Source.t; start : int }
  | Children of { nodes : green array; starts : int array }

module Intern = Hashtbl.Make (struct
  type t = green

  let hash node = node.hash

  let equal left right =
    left.kind = right.kind && left.width = right.width
    &&
    match (left.shape, right.shape) with
    | Token a, Token b ->
        Source.equal_slice a.source ~start:a.start b.source ~other_start:b.start
          ~length:left.width
    | Children a, Children b ->
        Array.length a.nodes = Array.length b.nodes
        && Array.for_all2 ( == ) a.nodes b.nodes
    | _ -> false
end)

type store = { owner : unit ref; capacity : int; cache : green Intern.t }
type red = { green : green; parent : red option; offset : int }

let create_store ~capacity =
  if capacity < 0 then invalid_arg "Tree.create_store: negative capacity";
  { owner = ref (); capacity; cache = Intern.create (min capacity 4096) }

let cached_nodes store = Intern.length store.cache
let combine a b = a * 65599 lxor b land max_int

let intern store candidate =
  match Intern.find_opt store.cache candidate with
  | Some existing -> existing
  | None ->
      if Intern.length store.cache < store.capacity then
        Intern.add store.cache candidate candidate;
      candidate

let token store kind source ~start ~length =
  if
    start < 0 || length <= 0
    || start > Source.length source
    || length > Source.length source - start
  then invalid_arg "Tree.token: invalid or empty byte range";
  let hash = ref (Hashtbl.hash kind) in
  for index = start to start + length - 1 do
    hash := combine !hash (Char.code (Source.byte source index))
  done;
  intern store
    {
      owner = store.owner;
      kind;
      width = length;
      hash = !hash;
      shape = Token { source; start };
    }

let node store kind children =
  let width = ref 0 in
  let hash = ref (Hashtbl.hash kind) in
  let starts = Array.make (Array.length children) 0 in
  Array.iteri
    (fun index (child : green) ->
      if child.owner != store.owner then
        invalid_arg "Tree.node: mixed store owners";
      if child.width > max_int - !width then
        invalid_arg "Tree.node: width overflow";
      starts.(index) <- !width;
      width := !width + child.width;
      hash := combine !hash child.hash)
    children;
  intern store
    {
      owner = store.owner;
      kind;
      width = !width;
      hash = !hash;
      shape = Children { nodes = Array.copy children; starts };
    }

let width (node : green) = node.width
let same left right = left == right
let root green = { green; parent = None; offset = 0 }
let green view = view.green
let kind view = view.green.kind
let offset view = view.offset
let end_offset view = view.offset + view.green.width
let parent view = view.parent

let child_count view =
  match view.green.shape with
  | Token _ -> 0
  | Children children -> Array.length children.nodes

let child view index =
  match view.green.shape with
  | Token _ -> None
  | Children children ->
      if index < 0 || index >= Array.length children.nodes then None
      else
        Some
          {
            green = children.nodes.(index);
            parent = Some view;
            offset = view.offset + children.starts.(index);
          }

let token_text view =
  match view.green.shape with
  | Children _ -> None
  | Token token ->
      Source.slice token.source ~start:token.start ~length:view.green.width

(* A stack of array cursors bounds traversal scratch space by tree depth, not
   sibling count. None of these operations recurse on the native call stack. *)
let iter_tokens consume tree =
  let current = ref (Some tree) in
  let stack = ref [] in
  while Option.is_some !current || !stack <> [] do
    match !current with
    | Some node -> (
        current := None;
        match node.shape with
        | Token token -> consume token.source token.start node.width
        | Children children ->
            if Array.length children.nodes > 0 then (
              current := Some children.nodes.(0);
              stack := (children.nodes, 1) :: !stack))
    | None -> (
        match !stack with
        | [] -> ()
        | (nodes, index) :: rest ->
            if index = Array.length nodes then stack := rest
            else (
              current := Some nodes.(index);
              stack := (nodes, index + 1) :: rest))
  done

let write channel tree =
  iter_tokens
    (fun source start length ->
      output_substring channel (Source.text source) start length)
    tree

let to_string tree =
  if tree.width > Sys.max_string_length then
    invalid_arg "Tree.to_string: source too large";
  let output = Bytes.create tree.width in
  let position = ref 0 in
  iter_tokens
    (fun source start length ->
      Bytes.blit_string (Source.text source) start output !position length;
      position := !position + length)
    tree;
  Bytes.unsafe_to_string output

module Query = struct
  type predicate = red -> bool

  let kind_is expected view = kind view = expected

  let within ~start ~length view =
    start >= 0 && length >= 0
    && start <= max_int - length
    && view.offset >= start
    && end_offset view <= start + length

  let both left right view = left view && right view

  let walk consume initial =
    let current = ref (Some initial) in
    let stack = ref [] in
    let stopped = ref false in
    while (not !stopped) && (Option.is_some !current || !stack <> []) do
      match !current with
      | Some view ->
          current := None;
          if not (consume view) then stopped := true
          else if child_count view > 0 then (
            current := child view 0;
            stack := (view, 1) :: !stack)
      | None -> (
          match !stack with
          | [] -> ()
          | (view, index) :: rest ->
              if index = child_count view then stack := rest
              else (
                current := child view index;
                stack := (view, index + 1) :: rest))
    done

  let fold combine initial root =
    let result = ref initial in
    walk
      (fun view ->
        result := combine !result view;
        true)
      root;
    !result

  let find_first predicate root =
    let found = ref None in
    walk
      (fun view ->
        if predicate view then (
          found := Some view;
          false)
        else true)
      root;
    !found

  let ancestors combine initial view =
    let result = ref initial in
    let current = ref view.parent in
    while Option.is_some !current do
      match !current with
      | None -> ()
      | Some parent ->
          result := combine !result parent;
          current := parent.parent
    done;
    !result

  let at_byte position view =
    if position < view.offset || position >= end_offset view then None
    else
      let current = ref view in
      let searching = ref true in
      while !searching do
        match !current.green.shape with
        | Token _ -> searching := false
        | Children children -> (
            let relative = position - !current.offset in
            (* Upper bound handles zero-width recovery nodes at the same offset. *)
            let low = ref 0 in
            let high = ref (Array.length children.nodes) in
            while !low < !high do
              let middle = !low + ((!high - !low) / 2) in
              if children.starts.(middle) <= relative then low := middle + 1
              else high := middle
            done;
            match child !current (!low - 1) with
            | Some next -> current := next
            | None -> assert false)
      done;
      Some !current
end
