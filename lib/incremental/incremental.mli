type engine
(** Single-owner, in-memory dependency queries with result backdating. Callbacks
    and equality predicates must be pure except for reads through the supplied
    reader. Policies and settings must be explicit input queries. *)

type reader
type 'a query
type 'a input

exception Cycle of int

type resource = Work_steps | Dependency_depth

exception Resource_exhausted of resource

val create : ?max_steps:int -> ?max_depth:int -> unit -> engine @@ portable
(** Each [get] permits at most [max_steps] query visits, including cached reads,
    and [max_depth] simultaneously unverified derived queries. Defaults are
    1,000,000 visits and depth 256. Limits must be nonnegative. These quotas do
    not preempt arbitrary computation or equality callbacks. *)

val input : engine -> equal:('a -> 'a -> bool) -> 'a -> 'a input @@ portable
val source : 'a input -> 'a query @@ portable

val derive : engine -> equal:('a -> 'a -> bool) -> (reader -> 'a) -> 'a query
  @@ portable

val set : engine -> 'a input -> 'a -> unit @@ portable

val get : engine -> 'a query -> 'a @@ portable
(** Resource exhaustion unwinds active readers and evaluation guards. Completed
    dependencies may stay cached; the failed query never publishes its partial
    result. Each new [get] starts a fresh work allowance. *)

val read : reader -> 'a query -> 'a @@ portable
val executions : 'a query -> int @@ portable
