type kind =
  | Name
  | Keyword
  | Decimal
  | String
  | Character
  | Whitespace
  | Newline
  | Bom
  | Line_comment
  | Block_comment
  | Pragma
  | Hole
  | Underscore
  | Left_paren
  | Right_paren
  | Left_brace
  | Right_brace
  | Dot
  | Semicolon
  | At
  | Colon
  | Equals
  | Arrow
  | Lambda
  | Forall
  | Bar
  | Invalid
  | End

type token = private #{
  kind : kind;
  start : int;
  length : int;
  line : int;
  column : int;
}

type error =
  | Invalid_utf8
  | Control_character
  | Invalid_name
  | Unterminated_comment
  | Unterminated_literal
  | Unterminated_hole

type diagnostic = { error : error; start : int; length : int }
type resource = Source_bytes | Tokens | Nesting

exception Resource_exhausted of resource

type t

val scan :
  ?max_bytes:int ->
  ?max_tokens:int ->
  ?max_depth:int ->
  ?max_diagnostics:int ->
  Source.t ->
  t

val source : t -> Source.t
val count : t -> int

val token : t -> int -> token
[@@zero_alloc]
(** Index [count] returns a virtual zero-width EOF token. *)

val text : t -> int -> string
val matches : t -> int -> string -> bool [@@zero_alloc]
val diagnostics : t -> diagnostic list
val has_errors : t -> bool
val omitted_diagnostics : t -> int
val is_trivia : kind -> bool [@@zero_alloc]
val kind_name : kind -> string

val tree : Tree.store -> t -> Tree.green
(** Materialize green leaves borrowing the same immutable source. *)
