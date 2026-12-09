type t = string
type error = Invalid_range | Too_large

let[@zero_alloc] of_string text = text
let text source = source
let[@zero_alloc] length source = String.length source
let[@zero_alloc] byte source index = String.get source index

(* Subtraction after the lower-bound checks avoids overflow in [start + length]. *)
let[@zero_alloc] contains source ~start ~length =
  start >= 0 && length >= 0
  && start <= String.length source
  && length <= String.length source - start

let slice source ~start ~length =
  if contains source ~start ~length then Some (String.sub source start length)
  else None

let[@zero_alloc] equal_slice source ~start other ~other_start ~length =
  if
    (not (contains source ~start ~length))
    || not (contains other ~start:other_start ~length)
  then false
  else
    let rec compare index =
      index = length
      || source.[start + index] = other.[other_start + index]
         && compare (index + 1)
    in
    compare 0

let replace source ~start ~removed ~inserted =
  if not (contains source ~start ~length:removed) then Error Invalid_range
  else
    let retained = String.length source - removed in
    let added = String.length inserted in
    if added > Sys.max_string_length - retained then Error Too_large
    else if
      removed = added
      && equal_slice source ~start inserted ~other_start:0 ~length:added
    then Ok source
    else
      let result = Bytes.create (retained + added) in
      Bytes.blit_string source 0 result 0 start;
      Bytes.blit_string inserted 0 result start added;
      let suffix = start + removed in
      Bytes.blit_string source suffix result (start + added)
        (String.length source - suffix);
      (* [result] has one owner and is never mutated after publication. *)
      Ok (Bytes.unsafe_to_string result)
