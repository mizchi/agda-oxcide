exception Framing_error of string
exception Invalid_request

val read : ?max_bytes:int -> in_channel -> string option
(** Content-Length frames with CRLF headers. Bound headers to 8 KiB / 32 fields
    and bodies to 16 MiB by default. Return [None] only at a clean frame
    boundary. A malformed frame cannot be resynchronized and ends the transport. *)

val write : ?max_bytes:int -> out_channel -> string -> unit
(** The byte length is independent of Unicode character counts. Flush one frame. *)

type request = { id : Json.t option; method_ : string; params : Json.t option }

val request : Json.t -> request
(** Decode one request object, retaining IDs exactly. This does not implement
    batch dispatch or interpret responses. Duplicate envelope fields fail. *)

val response : id:Json.t -> Json.t -> Json.t
val error : id:Json.t -> code:int -> string -> Json.t
val notification : method_:string -> Json.t -> Json.t
