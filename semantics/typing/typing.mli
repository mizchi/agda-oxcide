type visibility = Explicit | Implicit

type term =
  | Var of int
  | Global of int
  | Sort of int
  | Pi of visibility * term * term
  | Lam of visibility * term
  | App of visibility * term * term

type error =
  | Unbound_variable of int
  | Unknown_global of int
  | Expected_type
  | Cannot_infer_lambda
  | Not_a_function
  | Visibility_mismatch
  | Type_mismatch
  | Invalid_universe

exception Error of error

type resource = Steps | Depth | Globals

exception Resource_exhausted of resource

type t
type expected

val create : ?max_steps:int -> ?max_depth:int -> ?max_globals:int -> unit -> t
val globals : t -> int
val remaining_steps : t -> int

val define : t -> type_:term -> body:term -> int
(** Validate the annotation and body before publishing an acyclic definition.
    References can only name earlier checked globals. *)

val prepare : t -> term -> expected
val visibility : expected -> visibility option
val locals : expected -> int

val accepts : expected -> term -> bool
(** Check an open candidate against the cursor's typed local context. Refusal
    consumes work; resource exhaustion propagates instead of becoming false. *)

val enter : expected -> expected
(** Open a dependent codomain with a fresh neutral local. *)

val define_prepared : expected -> body:term -> int
(** Only a root expected type can publish a checked global. *)

val check : t -> type_:term -> term -> unit
val infer : t -> term -> term
val normalize : t -> type_:term -> term -> term
val global_type : t -> int -> term
val definition : t -> int -> term
val error_message : error -> string
