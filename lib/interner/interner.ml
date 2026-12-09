type symbol = { owner : unit ref; spelling : string }

type t = {
  owner : unit ref;
  capacity : int;
  mutable count : int;
  seed : int;
  buckets : (int, symbol list) Hashtbl.t;
}

exception Capacity_exhausted

let create ~capacity =
  if capacity < 0 then invalid_arg "Interner.create: negative capacity";
  {
    owner = ref ();
    capacity;
    count = 0;
    seed = Random.bits ();
    buckets = Hashtbl.create ~random:true (min capacity 4096);
  }

let length interner = interner.count

let[@zero_alloc] rec find source start length = function
  | [] -> raise Not_found
  | symbol :: rest ->
      if
        String.length symbol.spelling = length
        && Source.equal_slice source ~start
             (Source.of_string symbol.spelling)
             ~other_start:0 ~length
      then symbol
      else find source start length rest

let intern interner source ~start ~length =
  if
    start < 0 || length < 0
    || start > Source.length source
    || length > Source.length source - start
  then invalid_arg "Interner.intern: invalid byte range";
  let hash = ref interner.seed in
  for index = start to start + length - 1 do
    hash := !hash lxor Char.code (Source.byte source index) * 65599 land max_int
  done;
  let bucket = try Hashtbl.find interner.buckets !hash with Not_found -> [] in
  match find source start length bucket with
  | symbol -> symbol
  | exception Not_found ->
      if interner.count = interner.capacity then raise Capacity_exhausted;
      let spelling =
        match Source.slice source ~start ~length with
        | Some spelling -> spelling
        | None -> assert false
      in
      let symbol = { owner = interner.owner; spelling } in
      Hashtbl.replace interner.buckets !hash (symbol :: bucket);
      interner.count <- interner.count + 1;
      symbol

let text interner (symbol : symbol) =
  if symbol.owner != interner.owner then
    invalid_arg "Interner.text: foreign owner";
  symbol.spelling

let same left right = left == right
