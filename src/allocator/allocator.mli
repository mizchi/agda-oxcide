type t
(** Single-owner byte arena. Reset invalidates every previous allocation. This
    storage must never contain fabricated GC-managed values. *)

type owner

type allocation = private #{
  owner : owner;
  generation : int;
  offset : int;
  length : int;
}

exception Exhausted

val create : capacity:int -> t
val used : t -> int [@@zero_alloc]
val capacity : t -> int [@@zero_alloc]
val alloc : t -> size:int -> alignment:int -> allocation [@@zero_alloc]
val reset : t -> unit
val valid : t -> allocation -> bool [@@zero_alloc]
val set : t -> allocation -> int -> char -> unit
val get : t -> allocation -> int -> char
val copy : t -> allocation -> string
