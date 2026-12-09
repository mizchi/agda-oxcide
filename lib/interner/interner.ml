type symbol = { owner : unit ref; spelling : string; hash : int; index : int }

type t = {
  owner : unit ref;
  capacity : int;
  max_bytes : int;
  max_length : int;
  max_bucket_length : int;
  mutable count : int;
  mutable bytes : int;
  seed : int;
  mutable buckets : symbol list array;
}

type resource = Spelling_bytes | Retained_bytes | Collision_chain

exception Capacity_exhausted
exception Resource_exhausted of resource

let create_with_limits ~capacity ~max_bytes ~max_length ~max_bucket_length =
  if capacity < 0 || max_bytes < 0 || max_length < 0 || max_bucket_length < 0
  then invalid_arg "Interner.create_with_limits: negative limit";
  {
    owner = ref ();
    capacity;
    max_bytes;
    max_length;
    max_bucket_length;
    count = 0;
    bytes = 0;
    seed = Random.bits ();
    buckets = Array.make 1 [];
  }

let create ~capacity =
  create_with_limits ~capacity
    ~max_bytes:(64 * 1024 * 1024)
    ~max_length:(1024 * 1024) ~max_bucket_length:64

let length interner = interner.count
let retained_bytes interner = interner.bytes
let bucket_index hash buckets = hash land (Array.length buckets - 1)

let[@zero_alloc] rec find hash source start length = function
  | [] -> raise Not_found
  | symbol :: rest ->
      if
        symbol.hash = hash
        && String.length symbol.spelling = length
        && Source.equal_slice source ~start
             (Source.of_string symbol.spelling)
             ~other_start:0 ~length
      then symbol
      else find hash source start length rest

(* Doubling splits each chain; it never lengthens one. Build the replacement
   before publishing it so an allocation failure cannot discard old entries. *)
let grow interner =
  let size = Array.length interner.buckets in
  if
    interner.count >= size && size < interner.capacity
    && size <= Sys.max_array_length / 2
  then (
    let buckets = Array.make (size * 2) [] in
    Array.iter
      (List.iter (fun symbol ->
           let index = bucket_index symbol.hash buckets in
           buckets.(index) <- symbol :: buckets.(index)))
      interner.buckets;
    interner.buckets <- buckets)

let[@zero_alloc] hash_slice interner source ~start ~length =
  if
    start < 0 || length < 0
    || start > Source.length source
    || length > Source.length source - start
  then invalid_arg "Interner: invalid byte range";
  if length > interner.max_length then raise (Resource_exhausted Spelling_bytes);
  let hash = ref interner.seed in
  for index = start to start + length - 1 do
    hash := !hash lxor Char.code (Source.byte source index) * 65599 land max_int
  done;
  !hash

let lookup interner source ~start ~length =
  let hash = hash_slice interner source ~start ~length in
  let bucket = interner.buckets.(bucket_index hash interner.buckets) in
  match find hash source start length bucket with
  | symbol -> Some symbol
  | exception Not_found -> None

let intern interner source ~start ~length =
  let hash = hash_slice interner source ~start ~length in
  let bucket = interner.buckets.(bucket_index hash interner.buckets) in
  match find hash source start length bucket with
  | symbol -> symbol
  | exception Not_found ->
      if interner.count = interner.capacity then raise Capacity_exhausted;
      if length > interner.max_bytes - interner.bytes then
        raise (Resource_exhausted Retained_bytes);
      grow interner;
      let index = bucket_index hash interner.buckets in
      let bucket = interner.buckets.(index) in
      if List.length bucket >= interner.max_bucket_length then
        raise (Resource_exhausted Collision_chain);
      let spelling =
        match Source.slice source ~start ~length with
        | Some spelling -> spelling
        | None -> assert false
      in
      let symbol =
        { owner = interner.owner; spelling; hash; index = interner.count }
      in
      interner.buckets.(index) <- symbol :: bucket;
      interner.count <- interner.count + 1;
      interner.bytes <- interner.bytes + length;
      symbol

let text interner (symbol : symbol) =
  if symbol.owner != interner.owner then
    invalid_arg "Interner.text: foreign owner";
  symbol.spelling

let same left right = left == right

let[@zero_alloc] index interner (symbol : symbol) =
  if symbol.owner != interner.owner then
    invalid_arg "Interner.index: foreign owner";
  symbol.index
