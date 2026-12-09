type t
type position = private #{ line : int; character : int }

exception Resource_exhausted

val create : ?max_bytes:int -> ?max_lines:int -> Source.t -> t
val lines : t -> int

val position : t -> offset:int -> position
[@@zero_alloc]
(** Zero-based lines and UTF-16 units. Byte offsets inside a scalar or line
    ending clamp to its preceding position. Invalid offsets raise
    Invalid_argument. *)

val byte_offset : t -> line:int -> character:int -> int
[@@zero_alloc]
(** Reject out-of-range positions and positions splitting a surrogate pair. *)
