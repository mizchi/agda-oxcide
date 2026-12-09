type t
type step = { messages : Json.t list; exit_code : int option }

val create : ?workspace:Workspace.t -> unit -> t
val handle : t -> Json.t -> step

val receive : t -> string -> step
(** A serial LSP session over the shared workspace. Full-text synchronization,
    versioned diagnostics, formatting edits, and flat document symbols use the
    same cached syntax. Only implemented capabilities are advertised. *)

val serve : in_channel -> out_channel -> int
(** Serve framed messages until exit or EOF. Protocol output is framed JSON
    only. Malformed framing raises [Json_rpc.Framing_error]; malformed JSON is a
    recoverable message error. No subprocess or filesystem source reads occur. *)
