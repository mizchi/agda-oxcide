type engine
(** Single-owner, in-memory dependency queries with result backdating. Callbacks
    and equality predicates must be pure except for reads through the supplied
    reader. Policies and settings must be explicit input queries. *)

type reader
type 'a query
type 'a input

exception Cycle of int

val create : unit -> engine @@ portable
val input : engine -> equal:('a -> 'a -> bool) -> 'a -> 'a input @@ portable
val source : 'a input -> 'a query @@ portable

val derive : engine -> equal:('a -> 'a -> bool) -> (reader -> 'a) -> 'a query
  @@ portable

val set : engine -> 'a input -> 'a -> unit @@ portable
val get : engine -> 'a query -> 'a @@ portable
val read : reader -> 'a query -> 'a @@ portable
val executions : 'a query -> int @@ portable
