type owner = unit ref

type allocation = #{
  owner : owner;
  generation : int;
  offset : int;
  length : int;
}

type t = {
  owner : owner;
  storage : bytes;
  mutable used : int;
  mutable generation : int;
}

exception Exhausted

let create ~capacity =
  if capacity < 0 || capacity > Sys.max_string_length then
    invalid_arg "Allocator.create: capacity";
  { owner = ref (); storage = Bytes.create capacity; used = 0; generation = 0 }

let[@zero_alloc] used arena = arena.used
let[@zero_alloc] capacity arena = Bytes.length arena.storage

let[@zero_alloc] alloc arena ~size ~alignment =
  if size < 0 || alignment <= 0 || alignment land (alignment - 1) <> 0 then
    invalid_arg "Allocator.alloc: size or alignment";
  let remaining = Bytes.length arena.storage - arena.used in
  let padding = -arena.used land (alignment - 1) in
  if padding > remaining || size > remaining - padding then raise Exhausted;
  let offset = arena.used + padding in
  arena.used <- offset + size;
  #{ owner = arena.owner; generation = arena.generation; offset; length = size }

let reset arena =
  if arena.generation = max_int then
    invalid_arg "Allocator.reset: generation exhausted";
  arena.generation <- arena.generation + 1;
  arena.used <- 0

let[@zero_alloc] valid arena (allocation : allocation) =
  allocation.#owner == arena.owner
  && allocation.#generation = arena.generation
  && allocation.#offset >= 0 && allocation.#length >= 0
  && allocation.#offset <= arena.used
  && allocation.#length <= arena.used - allocation.#offset

let check arena allocation index =
  if (not (valid arena allocation)) || index < 0 || index >= allocation.#length
  then invalid_arg "Allocator: stale, foreign, or out-of-bounds allocation"

let set arena allocation index byte =
  check arena allocation index;
  Bytes.set arena.storage (allocation.#offset + index) byte

let get arena allocation index =
  check arena allocation index;
  Bytes.get arena.storage (allocation.#offset + index)

let copy arena allocation =
  if not (valid arena allocation) then
    invalid_arg "Allocator.copy: stale or foreign allocation";
  Bytes.sub_string arena.storage allocation.#offset allocation.#length
