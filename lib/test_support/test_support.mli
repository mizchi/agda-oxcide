type case
(** Small, dependency-free assertions and named behavioral cases. *)

exception Assertion_failed of string

val fail : string -> 'a
val failf : ('a, unit, string, 'b) format4 -> 'a
val require : bool -> string -> unit
val equal_int : expected:int -> int -> unit
val equal_string : expected:string -> string -> unit
val same : 'a -> 'a -> unit
val raises : expected:string -> matches:(exn -> bool) -> (unit -> unit) -> unit
val invalid_argument : (unit -> unit) -> unit
val case : string -> (unit -> unit) -> case
val run : string -> case list -> unit
