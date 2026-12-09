(** Immutable, lossless green nodes with lazy red views and structural queries.
    Stores are single-owner, bounded interning caches, not global registries. *)
type kind = Root | Group | Text | Space | Comment | Delimiter | Error

type store
type green
type red

val create_store : capacity:int -> store
val cached_nodes : store -> int
val token : store -> kind -> Source.t -> start:int -> length:int -> green
val node : store -> kind -> green array -> green
val width : green -> int
val same : green -> green -> bool
val root : green -> red
val green : red -> green
val kind : red -> kind
val offset : red -> int
val end_offset : red -> int
val parent : red -> red option
val child_count : red -> int
val child : red -> int -> red option
val token_text : red -> string option

val write : out_channel -> green -> unit
(** Copy source bytes only when explicitly requested for output or validation. *)

val to_string : green -> string

module Query : sig
  type predicate = red -> bool

  val kind_is : kind -> predicate
  val within : start:int -> length:int -> predicate
  val both : predicate -> predicate -> predicate
  val fold : ('a -> red -> 'a) -> 'a -> red -> 'a
  val find_first : predicate -> red -> red option
  val ancestors : ('a -> red -> 'a) -> 'a -> red -> 'a

  val at_byte : int -> red -> red option
  (** Find the leaf owning a byte, using half-open intervals. EOF has no owner. *)
end
