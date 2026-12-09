open Test_support

let reference source needle ~start ~length =
  let limit = start + length in
  match String.index_from_opt source start needle with
  | Some position when position < limit -> position
  | _ -> limit

let compare_searches source needle ~start ~length =
  let expected = reference source needle ~start ~length in
  List.iter
    (fun (name, search) ->
      let actual = search source needle ~start ~length in
      if actual <> expected then
        failf "%s: source=%S needle=%C start=%d length=%d expected=%d actual=%d"
          name source needle start length expected actual)
    [ ("scalar", Byte_scan.scalar); ("SWAR", Byte_scan.swar) ]

let every_byte_lane_and_subrange_agrees_with_the_reference () =
  for needle = 0 to 255 do
    for position = 0 to 20 do
      let source = Bytes.make 21 (Char.chr ((needle + 1) mod 256)) in
      Bytes.set source position (Char.chr needle);
      let source = Bytes.to_string source in
      for start = 0 to 21 do
        for length = 0 to 21 - start do
          compare_searches source (Char.chr needle) ~start ~length
        done
      done
    done
  done

let random_ranges_agree_with_the_reference () =
  let random = Random.State.make [| 0x41; 0x80; 0xff |] in
  for _ = 1 to 20000 do
    let size = Random.State.int random 256 in
    let source =
      String.init size (fun _ -> Char.chr (Random.State.int random 256))
    in
    let start = Random.State.int random (size + 1) in
    let length = Random.State.int random (size - start + 1) in
    compare_searches source
      (Char.chr (Random.State.int random 256))
      ~start ~length
  done

let empty_and_absent_ranges_return_the_range_end () =
  List.iter
    (fun search ->
      equal_int ~expected:0 (search "" 'a' ~start:0 ~length:0);
      equal_int ~expected:2 (search "baab" 'a' ~start:2 ~length:0);
      equal_int ~expected:2 (search "bbab" 'a' ~start:0 ~length:2);
      equal_int ~expected:4 (search "bbbb" 'a' ~start:1 ~length:3))
    [ Byte_scan.scalar; Byte_scan.swar ]

let invalid_ranges_are_rejected () =
  List.iter
    (fun search ->
      List.iter
        (fun (start, length) ->
          invalid_argument (fun () -> ignore (search "abc" 'a' ~start ~length)))
        [
          (-1, 0);
          (0, -1);
          (4, 0);
          (1, max_int);
          (max_int, 0);
          (min_int, 0);
          (0, min_int);
        ])
    [ Byte_scan.scalar; Byte_scan.swar ]

let () =
  run "byte_scan"
    [
      case "every byte, lane, and subrange agrees with an independent reference"
        every_byte_lane_and_subrange_agrees_with_the_reference;
      case "20,000 seeded random ranges agree with the reference"
        random_ranges_agree_with_the_reference;
      case "empty and absent ranges return the range end"
        empty_and_absent_ranges_return_the_range_end;
      case "invalid ranges are rejected" invalid_ranges_are_rejected;
    ]
