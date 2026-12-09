type t
type document

type resource =
  | Source_bytes
  | Total_bytes
  | Documents
  | Uri_identities
  | Uri_bytes

exception Resource_exhausted of resource
exception Already_open
exception Closed_document
exception Stale_version

val create :
  ?max_documents:int ->
  ?max_uris:int ->
  ?max_source_bytes:int ->
  ?max_total_bytes:int ->
  ?max_steps:int ->
  unit ->
  t
(** Single-owner session. Defaults: 128 open documents, 4096 lifetime URI
    identities, 16 MiB per source, 64 MiB current source bytes, and 1M typing
    steps per check/proof query. Query caches have additional bounded overhead. *)

val open_document : t -> uri:string -> version:int -> Source.t -> document
val find : t -> uri:string -> document option
val change : t -> document -> version:int -> Source.t -> unit

val close : t -> document -> unit
(** Versions strictly increase while open. Failed changes preserve the previous
    version and source. Reopening creates a fresh query graph. Closed URI
    identities remain bounded by [max_uris]; unknown lookups never insert. *)

val uri : document -> string
val version : document -> int
val source : document -> Source.t
val tokens : document -> (Lexer.t, Check.diagnostic) result
val surface : document -> (Surface.t, Check.diagnostic) result
val check : document -> (Check.t, Check.diagnostic) result
val format : document -> (Formatter.edit list, Check.diagnostic) result
val lint : document -> (Linter.report, Check.diagnostic) result
val prove : document -> (Prover.t, Check.diagnostic) result
val positions : document -> Text_index.t

type statistics = { scans : int; parses : int; checks : int; proofs : int }

val statistics : document -> statistics
(** Execution counters used to verify cache reuse, independent of timing noise. *)
