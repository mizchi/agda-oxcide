type solution = { token : int; replacement : string }

type t = {
  checked : Check.t;
  solutions : solution list;
  remaining_search : int;
}

val run :
  ?max_bytes:int ->
  ?max_steps:int ->
  ?max_search:int ->
  ?max_goals:int ->
  Source.t ->
  (t, Check.diagnostic) result
(** Bounded function-introduction and assumption search. Every candidate is
    checked again as part of the completed definition before results publish. *)

val from_surface :
  ?max_steps:int ->
  ?max_search:int ->
  ?max_goals:int ->
  Surface.t ->
  (t, Check.diagnostic) result
