type t
type diagnostic = { token : int; message : string }

exception Error of diagnostic
exception Resource_exhausted

val check : ?max_steps:int -> Surface.t -> t
val declarations : t -> int

val kernel : t -> Kernel.t
(** The result owns its checked kernel; there is no process-global environment. *)
