type edit = private {
  token : int;
  start : int;
  removed : int;
  inserted : string;
}

exception Invalid_source
exception Resource_exhausted

val plan : ?max_edits:int -> Lexer.t -> edit list

val render : ?max_edits:int -> Lexer.t -> string
(** Initial rules remove trailing ASCII spaces/tabs and add a final newline.
    Comments, literals, holes, indentation, and line-ending spelling are
    retained. *)
