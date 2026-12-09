type t
type kind = Lexical | Syntax | Typing | Resource

type diagnostic = {
  kind : kind;
  start : int;
  length : int;
  line : int;
  column : int;
  message : string;
}

val run :
  ?max_bytes:int ->
  ?max_steps:int ->
  ?solve:Elaborator.solver ->
  Source.t ->
  (t, diagnostic) result

val declarations : t -> int
val scan : ?max_bytes:int -> Source.t -> (Lexer.t, diagnostic) result
val parse : Lexer.t -> (Surface.t, diagnostic) result

val from_surface :
  ?max_steps:int ->
  ?solve:Elaborator.solver ->
  Surface.t ->
  (t, diagnostic) result
(** Check an existing source-owned view without lexing or parsing again. *)

val syntax : t -> Surface.t
val remaining_steps : t -> int
val lexical_diagnostic : Lexer.t -> diagnostic option
