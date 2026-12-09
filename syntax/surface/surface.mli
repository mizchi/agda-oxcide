type visibility = Explicit | Implicit
type binder = private { name : int option; visibility : visibility }

type expression = private {
  tokens : Lexer.t;
  first : int;
  last : int;
  form : form;
}

and form =
  | Name of int
  | Universe of int
  | Goal
  | Group of expression
  | Function of binder * expression * expression
  | Lambda of binder * expression
  | Application of visibility * expression * expression

type declaration = private {
  name : int;
  signature : expression;
  parameters : binder list;
  body : expression;
}

type t
type diagnostic = { token : int; message : string }

exception Error of diagnostic
exception Resource_exhausted

val parse : ?max_depth:int -> ?max_nodes:int -> Lexer.t -> t
val tokens : t -> Lexer.t
val declarations : t -> declaration list

val tree : t -> Tree.green
(** Materialize the lossless green tree on first access and reuse it thereafter. *)

val module_name : t -> int list
