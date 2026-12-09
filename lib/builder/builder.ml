type t = { mutable storage : bytes; mutable used : int; limit : int }

let create ~initial_capacity ~limit =
  if
    initial_capacity < 0 || limit < initial_capacity
    || limit > Sys.max_string_length
  then invalid_arg "Builder.create: capacity or limit";
  { storage = Bytes.create initial_capacity; used = 0; limit }

let[@zero_alloc] length builder = builder.used
let[@zero_alloc] capacity builder = Bytes.length builder.storage
let[@zero_alloc] clear builder = builder.used <- 0

let reserve builder added =
  if added > builder.limit - builder.used then
    invalid_arg "Builder: size limit exceeded";
  let required = builder.used + added in
  let capacity = Bytes.length builder.storage in
  if required > capacity then (
    let doubled =
      if capacity > builder.limit - capacity then builder.limit
      else capacity * 2
    in
    let storage = Bytes.create (max required doubled) in
    Bytes.blit builder.storage 0 storage 0 builder.used;
    builder.storage <- storage)

let append_slice builder source ~start ~length =
  if
    start < 0 || length < 0
    || start > String.length source
    || length > String.length source - start
  then invalid_arg "Builder.append_slice: invalid byte range";
  reserve builder length;
  Bytes.blit_string source start builder.storage builder.used length;
  builder.used <- builder.used + length

let append builder source =
  append_slice builder source ~start:0 ~length:(String.length source)

let contents builder = Bytes.sub_string builder.storage 0 builder.used

let append_bytes_slice builder source ~start ~length =
  if
    start < 0 || length < 0
    || start > Bytes.length source
    || length > Bytes.length source - start
  then invalid_arg "Builder.append_bytes_slice: invalid byte range";
  reserve builder length;
  Bytes.blit source start builder.storage builder.used length;
  builder.used <- builder.used + length
