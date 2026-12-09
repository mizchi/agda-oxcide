(** Immutable, byte-addressed source snapshots. No UTF-8 validity is assumed. *)
type t

type error = Invalid_range | Too_large

val of_string : string -> t [@@zero_alloc]
val text : t -> string
val length : t -> int [@@zero_alloc]
val byte : t -> int -> char [@@zero_alloc]

(** Return a copied slice, or [None] for an invalid half-open byte range. *)
val slice : t -> start:int -> length:int -> string option

(** Compare byte ranges without allocating token strings. *)
val equal_slice : t -> start:int -> t -> other_start:int -> length:int -> bool [@@zero_alloc]

(** Replace a byte range. Old snapshots remain valid. A no-op reuses its input.
    The initial flat representation copies O(source size) bytes for an edit. *)
val replace : t -> start:int -> removed:int -> inserted:string -> (t, error) result
