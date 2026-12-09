type t
(** Immutable, byte-addressed source snapshots. No UTF-8 validity is assumed. *)

type error = Invalid_range | Too_large

val of_string : string -> t [@@zero_alloc]
val text : t -> string
val length : t -> int [@@zero_alloc]
val byte : t -> int -> char [@@zero_alloc]

val slice : t -> start:int -> length:int -> string option
(** Return a copied slice, or [None] for an invalid half-open byte range. *)

val equal_slice : t -> start:int -> t -> other_start:int -> length:int -> bool
[@@zero_alloc]
(** Compare byte ranges without allocating token strings. *)

val replace :
  t -> start:int -> removed:int -> inserted:string -> (t, error) result
(** Replace a byte range. Old snapshots remain valid. A no-op reuses its input.
    The initial flat representation copies O(source size) bytes for an edit. *)
