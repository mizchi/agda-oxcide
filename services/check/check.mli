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
val syntax : t -> Surface.t
val remaining_steps : t -> int
val lexical_diagnostic : Lexer.t -> diagnostic option
