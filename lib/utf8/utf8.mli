type decoded = private #{ scalar : int; width : int }
(** Malformed input returns scalar [-1] and consumes one byte. *)

val decode : string -> offset:int -> decoded
[@@zero_alloc]
(** Decode one RFC 3629 scalar. Reject overlong encodings, surrogates, values
    above U+10FFFF, and truncated sequences. Invalid offsets raise
    Invalid_argument. *)

val is_space : int -> bool [@@zero_alloc]
val valid : string -> bool [@@zero_alloc]

val encode_into : bytes -> offset:int -> int -> int
[@@zero_alloc]
(** Write one validated scalar and return its byte width. Invalid scalars and
    insufficient ranges are rejected before changing output. *)
