type t
(** A single-owner, resource-bounded string interner. Only misses copy text. *)

type symbol
type resource = Spelling_bytes | Retained_bytes | Collision_chain

exception Capacity_exhausted
exception Resource_exhausted of resource

val create : capacity:int -> t
(** Limit unique symbols to [capacity], retained spelling bytes to 64 MiB, one
    spelling to 1 MiB, and each collision chain to 64 entries. *)

val create_with_limits :
  capacity:int -> max_bytes:int -> max_length:int -> max_bucket_length:int -> t
(** Limits are nonnegative and immutable. Zero is valid. Retained byte
    accounting excludes object headers and table storage; [capacity] separately
    bounds entries and bucket growth. Hashes do not provide adversarial
    resistance. *)

val length : t -> int
val retained_bytes : t -> int

val intern : t -> Source.t -> start:int -> length:int -> symbol
(** Invalid ranges raise [Invalid_argument]. Resource limits raise the matching
    exception without changing existing symbols or either counter. Hits remain
    valid at capacity and byte limits. New entries can be refused by a chain
    limit even when other limits have space. *)

val text : t -> symbol -> string

val lookup : t -> Source.t -> start:int -> length:int -> symbol option
(** Read without inserting or consuming retained-byte or identity budgets. Range
    and spelling limits still apply. *)

val same : symbol -> symbol -> bool

val index : t -> symbol -> int
[@@zero_alloc]
(** Stable dense identity in this owner, assigned only to successful insertions. *)
