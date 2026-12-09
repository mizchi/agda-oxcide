let[@zero_alloc] check source start length =
  if
    start < 0 || length < 0
    || start > String.length source
    || length > String.length source - start
  then invalid_arg "Byte_scan: invalid byte range"

let[@zero_alloc] scalar source needle ~start ~length =
  check source start length;
  let position = ref start in
  let limit = start + length in
  while !position < limit && source.[!position] <> needle do
    incr position
  done;
  !position

(* Seven lanes fit below the sign bit of a native OCaml integer on the supported
   64-bit targets. Constructing the word explicitly is endian-independent and
   never reads past the validated range. No boxed int64 is needed. *)
let[@zero_alloc] word source position =
  Char.code source.[position]
  lor (Char.code source.[position + 1] lsl 8)
  lor (Char.code source.[position + 2] lsl 16)
  lor (Char.code source.[position + 3] lsl 24)
  lor (Char.code source.[position + 4] lsl 32)
  lor (Char.code source.[position + 5] lsl 40)
  lor (Char.code source.[position + 6] lsl 48)

let[@zero_alloc] swar source needle ~start ~length =
  check source start length;
  let low_bits = 0x01010101010101 in
  let high_bits = 0x80808080808080 in
  let repeated = Char.code needle * low_bits in
  let limit = start + length in
  let position = ref start in
  let candidate = ref false in
  while (not !candidate) && limit - !position >= 7 do
    let difference = word source !position lxor repeated in
    candidate :=
      (difference - low_bits) land lnot difference land high_bits <> 0;
    if not !candidate then position := !position + 7
  done;
  (* The mask can contain borrow-induced extra lane bits. Scalar refinement
     finds the first exact match rather than treating those bits as lane indices. *)
  while !position < limit && source.[!position] <> needle do
    incr position
  done;
  !position
