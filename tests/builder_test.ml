open Agx_core

let require condition message = if not condition then failwith message

let rejects action =
  try
    action ();
    false
  with Invalid_argument _ -> true

let () =
  for initial_capacity = 0 to 16 do
    let builder = Builder.create ~initial_capacity ~limit:1024 in
    let reference = ref "" in
    List.iter
      (fun part ->
        let published = Builder.contents builder in
        Builder.append builder part;
        require (published = !reference) "published string mutated";
        reference := !reference ^ part;
        require (Builder.contents builder = !reference) "chunk reconstruction";
        require
          (Builder.length builder = String.length !reference)
          "builder length")
      [ ""; "a"; "\000"; "λ"; "\255"; String.make 200 'x' ];
    let old_capacity = Builder.capacity builder in
    Builder.clear builder;
    require
      (Builder.length builder = 0 && Builder.capacity builder = old_capacity)
      "clear reuse";
    Builder.append_slice builder "01234" ~start:1 ~length:3;
    require (Builder.contents builder = "123") "slice append";
    List.iter
      (fun (start, length) ->
        require
          (rejects (fun () -> Builder.append_slice builder "abc" ~start ~length))
          "invalid slice";
        require
          (Builder.contents builder = "123")
          "failed append changed contents")
      [ (-1, 1); (0, -1); (max_int, 0); (1, max_int) ]
  done;
  let builder = Builder.create ~initial_capacity:0 ~limit:3 in
  Builder.append builder "abc";
  require (rejects (fun () -> Builder.append builder "d")) "limit ignored";
  require (Builder.contents builder = "abc") "limit failure changed contents";
  require
    (rejects (fun () -> ignore (Builder.create ~initial_capacity:4 ~limit:3)))
    "invalid capacity";
  print_endline "builder: growth, reuse, publication, ranges, and limits passed"
