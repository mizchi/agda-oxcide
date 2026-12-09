type t
type diagnostic = { token : int; message : string }

exception Error of diagnostic
exception Resource_exhausted

type solver =
  Kernel.expected ->
  string option list ->
  Surface.expression ->
  Kernel.term option

val check : ?max_steps:int -> ?solve:solver -> Surface.t -> t
val declarations : t -> int

val kernel : t -> Kernel.t
(** The result owns its checked kernel; there is no process-global environment. *)
