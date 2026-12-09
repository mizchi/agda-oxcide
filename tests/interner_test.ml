open Agx_core

let require condition message = if not condition then failwith message

let rejects action =
  try
    action ();
    false
  with Invalid_argument _ -> true

let () =
  let table = Interner.create ~capacity:512 in
  let source = Source.of_string "xxλ\000\255yy" in
  let first = Interner.intern table source ~start:2 ~length:4 in
  let second =
    Interner.intern table (Source.of_string "λ\000\255") ~start:0 ~length:4
  in
  require (Interner.same first second) "duplicate spelling not canonical";
  require (Interner.text table first = "λ\000\255") "spelling lost bytes";
  for byte = 0 to 255 do
    let spelling = String.make 1 (Char.chr byte) in
    let symbol =
      Interner.intern table (Source.of_string spelling) ~start:0 ~length:1
    in
    require (Interner.text table symbol = spelling) "byte spelling mismatch";
    require
      (Interner.same symbol
         (Interner.intern table (Source.of_string spelling) ~start:0 ~length:1))
      "one-byte duplicate not canonical"
  done;
  let bounded = Interner.create ~capacity:1 in
  let empty =
    Interner.intern bounded (Source.of_string "") ~start:0 ~length:0
  in
  require
    (Interner.same empty
       (Interner.intern bounded (Source.of_string "x") ~start:1 ~length:0))
    "empty spelling not canonical at capacity";
  (match Interner.intern bounded (Source.of_string "x") ~start:0 ~length:1 with
  | _ -> failwith "interner limit ignored"
  | exception Interner.Capacity_exhausted -> ());
  require (Interner.length bounded = 1) "capacity failure changed table";
  require
    (rejects (fun () -> ignore (Interner.text bounded first)))
    "foreign symbol accepted";
  require
    (rejects (fun () ->
         ignore (Interner.intern table source ~start:1 ~length:max_int)))
    "overflowing range accepted";
  require
    (rejects (fun () -> ignore (Interner.create ~capacity:(-1))))
    "negative capacity";
  print_endline
    "interner: canonical symbols, byte preservation, owners, and limits passed"
