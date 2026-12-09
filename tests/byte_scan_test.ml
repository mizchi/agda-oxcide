open Agx_core

let require condition message = if not condition then failwith message

let compare source needle start length =
  let expected = Byte_scan.scalar source needle ~start ~length in
  let actual = Byte_scan.swar source needle ~start ~length in
  require (actual = expected) "SWAR differs from scalar search"

let () =
  for needle = 0 to 255 do
    for position = 0 to 20 do
      let source = Bytes.make 21 (Char.chr ((needle + 1) mod 256)) in
      Bytes.set source position (Char.chr needle);
      let source = Bytes.to_string source in
      for start = 0 to 21 do
        for length = 0 to 21 - start do
          compare source (Char.chr needle) start length
        done
      done
    done
  done;
  let random = Random.State.make [| 0x41; 0x80; 0xff |] in
  for _ = 1 to 20000 do
    let size = Random.State.int random 256 in
    let source =
      String.init size (fun _ -> Char.chr (Random.State.int random 256))
    in
    let start = Random.State.int random (size + 1) in
    let length = Random.State.int random (size - start + 1) in
    compare source (Char.chr (Random.State.int random 256)) start length
  done;
  List.iter
    (fun search ->
      List.iter
        (fun (start, length) ->
          let rejected =
            try
              ignore (search "abc" 'a' ~start ~length);
              false
            with Invalid_argument _ -> true
          in
          require rejected "invalid range accepted")
        [ (-1, 0); (0, -1); (4, 0); (1, max_int); (max_int, 0) ])
    [ Byte_scan.scalar; Byte_scan.swar ];
  print_endline
    "byte_scan: exhaustive lanes/bytes/ranges and 20,000 random cases passed"
