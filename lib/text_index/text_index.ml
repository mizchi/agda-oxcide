type position = #{ line : int; character : int }

type t = {
  bytes : string;
  starts : int array;
  ends : int array;
  checkpoints : int array;
  columns : int array;
}

exception Resource_exhausted

let stride = 64
let lines index = Array.length index.starts

let line_ending bytes position =
  bytes.[position] = '\n' || bytes.[position] = '\r'

let ending_width bytes position =
  if
    bytes.[position] = '\r'
    && position + 1 < String.length bytes
    && bytes.[position + 1] = '\n'
  then 2
  else 1

let create ?(max_bytes = 16 * 1024 * 1024) ?(max_lines = 1_000_000) source =
  if max_bytes < 0 || max_lines < 0 then
    invalid_arg "Text_index.create: negative limit";
  let bytes = Source.text source in
  if String.length bytes > max_bytes || max_lines = 0 then
    raise Resource_exhausted;
  let count = ref 1 in
  let offset = ref 0 in
  while !offset < String.length bytes do
    if line_ending bytes !offset then (
      if !count = max_lines then raise Resource_exhausted;
      incr count;
      offset := !offset + ending_width bytes !offset)
    else incr offset
  done;
  let starts = Array.make !count 0 in
  let ends = Array.make !count 0 in
  let checkpoints = Array.make ((String.length bytes / stride) + 1) 0 in
  let columns = Array.make (Array.length checkpoints) 0 in
  let next_checkpoint = ref 1 in
  let line = ref 0 in
  let column = ref 0 in
  offset := 0;
  while !offset < String.length bytes do
    let decoded = Utf8.decode bytes ~offset:!offset in
    let ending = line_ending bytes !offset in
    let next =
      !offset + if ending then ending_width bytes !offset else decoded.#width
    in
    while
      !next_checkpoint < Array.length checkpoints
      && !next_checkpoint * stride < next
    do
      checkpoints.(!next_checkpoint) <- !offset;
      columns.(!next_checkpoint) <- !column;
      incr next_checkpoint
    done;
    if ending then (
      ends.(!line) <- !offset;
      incr line;
      starts.(!line) <- next;
      column := 0)
    else column := !column + if decoded.#scalar > 0xffff then 2 else 1;
    offset := next;
    if
      !next_checkpoint < Array.length checkpoints
      && !next_checkpoint * stride = next
    then (
      checkpoints.(!next_checkpoint) <- next;
      columns.(!next_checkpoint) <- !column;
      incr next_checkpoint)
  done;
  ends.(!line) <- String.length bytes;
  { bytes; starts; ends; checkpoints; columns }

let[@zero_alloc] position index ~offset =
  if offset < 0 || offset > String.length index.bytes then
    invalid_arg "Text_index.position: invalid offset";
  let low = ref 0 in
  let high = ref (Array.length index.starts) in
  while !low < !high do
    let middle = !low + ((!high - !low) / 2) in
    if index.starts.(middle) <= offset then low := middle + 1
    else high := middle
  done;
  let line = !low - 1 in
  let finish = index.ends.(line) in
  let target = if offset < finish then offset else finish in
  let block = target / stride in
  let use_checkpoint = index.checkpoints.(block) >= index.starts.(line) in
  let cursor =
    ref
      (if use_checkpoint then index.checkpoints.(block) else index.starts.(line))
  in
  let character = ref (if use_checkpoint then index.columns.(block) else 0) in
  let advancing = ref true in
  while !advancing && !cursor < target do
    let decoded = Utf8.decode index.bytes ~offset:!cursor in
    if decoded.#width > target - !cursor then advancing := false
    else (
      cursor := !cursor + decoded.#width;
      character := !character + if decoded.#scalar > 0xffff then 2 else 1)
  done;
  #{ line; character = !character }

let[@zero_alloc] byte_offset index ~line ~character =
  if line < 0 || line >= Array.length index.starts || character < 0 then
    invalid_arg "Text_index.byte_offset: invalid position";
  let start = index.starts.(line) in
  let finish = index.ends.(line) in
  let low = ref ((start + stride - 1) / stride) in
  let high = ref ((finish / stride) + 1) in
  while !low < !high do
    let middle = !low + ((!high - !low) / 2) in
    if index.columns.(middle) <= character then low := middle + 1
    else high := middle
  done;
  let block = !low - 1 in
  let use_checkpoint = block >= 0 && index.checkpoints.(block) >= start in
  let cursor =
    ref (if use_checkpoint then index.checkpoints.(block) else start)
  in
  let units = ref (if use_checkpoint then index.columns.(block) else 0) in
  while !cursor < finish && !units < character do
    let decoded = Utf8.decode index.bytes ~offset:!cursor in
    let width = if decoded.#scalar > 0xffff then 2 else 1 in
    if width > character - !units then
      invalid_arg "Text_index.byte_offset: split UTF-16 scalar";
    units := !units + width;
    cursor := !cursor + decoded.#width
  done;
  if !units <> character then
    invalid_arg "Text_index.byte_offset: column outside line";
  !cursor
