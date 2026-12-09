type t
(** A single-owner, capacity-bounded string interner. Only misses copy text. *)

type symbol

exception Capacity_exhausted

val create : capacity:int -> t
val length : t -> int
val intern : t -> Source.t -> start:int -> length:int -> symbol
val text : t -> symbol -> string
val same : symbol -> symbol -> bool
