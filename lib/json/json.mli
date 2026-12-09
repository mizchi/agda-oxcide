type t = private
  | Null
  | Bool of bool
  | Number of string
  | String of string
  | Array of t list
  | Object of (string * t) list
      (** Number lexemes retain their exact spelling, including integers beyond
          the machine range. Object member order and duplicate names are
          preserved. *)

type error = { offset : int; message : string }

exception Error of error
exception Resource_exhausted
exception Duplicate_member of string

val null : t
val bool : bool -> t
val int : int -> t
val string : string -> t
val array : t list -> t
val object_ : (string * t) list -> t

val parse : ?max_bytes:int -> ?max_nodes:int -> ?max_depth:int -> string -> t
(** Strict RFC 8259 syntax and UTF-8. Unpaired escaped surrogates are rejected. *)

val render : ?max_bytes:int -> ?max_nodes:int -> ?max_depth:int -> t -> string
(** Invalid UTF-8 strings are rejected. Input and output limits are independent. *)

val member : ?max_fields:int -> t -> string -> t option
(** Reject duplicate occurrences of the requested, decoded name. Protocol
    consumers must not silently choose between conflicting field values. *)

val integer : t -> int option
(** Only integer lexemes in the machine range are accepted; no rounding. *)
