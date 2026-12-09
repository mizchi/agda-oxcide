(** Single-owner, in-memory dependency queries with result backdating.
    Callbacks and equality predicates must be pure except for reads through the
    supplied reader. Policies and settings must be explicit input queries. *)
type engine
type reader
type 'a query
type 'a input

exception Cycle of int

val create : unit -> engine
val input : engine -> equal:('a -> 'a -> bool) -> 'a -> 'a input
val source : 'a input -> 'a query
val derive : engine -> equal:('a -> 'a -> bool) -> (reader -> 'a) -> 'a query
val set : engine -> 'a input -> 'a -> unit
val get : engine -> 'a query -> 'a
val read : reader -> 'a query -> 'a
val executions : 'a query -> int
