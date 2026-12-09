open Test_support

let create text = Text_index.create (Source.of_string text)

let positions_cover_unicode_crlf_and_empty_lines () =
  let index = create "aλ😀\r\nβ\n" in
  equal_int ~expected:3 (Text_index.lines index);
  List.iter
    (fun (offset, line, character) ->
      let actual = Text_index.position index ~offset in
      equal_int ~expected:line actual.#line;
      equal_int ~expected:character actual.#character)
    [
      (0, 0, 0);
      (1, 0, 1);
      (2, 0, 1);
      (3, 0, 2);
      (7, 0, 4);
      (8, 0, 4);
      (9, 1, 0);
      (11, 1, 1);
      (12, 2, 0);
    ];
  equal_int ~expected:7 (Text_index.byte_offset index ~line:0 ~character:4);
  invalid_argument (fun () ->
      ignore (Text_index.byte_offset index ~line:0 ~character:3));
  invalid_argument (fun () ->
      ignore (Text_index.byte_offset index ~line:1 ~character:2))

let checkpoints_round_trip_across_every_byte_alignment () =
  for prefix = 0 to 127 do
    let text = String.make prefix 'x' ^ "λ😀\r\nβ" in
    let index = create text in
    List.iter
      (fun (offset, line, character) ->
        let point = Text_index.position index ~offset in
        equal_int ~expected:line point.#line;
        equal_int ~expected:character point.#character;
        equal_int ~expected:offset
          (Text_index.byte_offset index ~line ~character))
      [
        (prefix, 0, prefix);
        (prefix + 2, 0, prefix + 1);
        (prefix + 6, 0, prefix + 3);
        (prefix + 8, 1, 0);
        (prefix + 10, 1, 1);
      ];
    let inside = Text_index.position index ~offset:(prefix + 1) in
    equal_int ~expected:prefix inside.#character;
    let ending = Text_index.position index ~offset:(prefix + 7) in
    equal_int ~expected:0 ending.#line;
    equal_int ~expected:(prefix + 3) ending.#character
  done

let arbitrary_boundaries_agree_with_standard_unicode_decoding () =
  let random = Random.State.make [| 0x16; 0x64 |] in
  let pieces = [| "a"; "λ"; "😀"; "\n"; "\t"; "β" |] in
  for _ = 1 to 1000 do
    let text =
      List.init (Random.State.int random 128) (fun _ ->
          pieces.(Random.State.int random 6))
      |> String.concat ""
    in
    let index = create text in
    let offset = ref 0 in
    let line = ref 0 in
    let character = ref 0 in
    while !offset <= String.length text do
      let point = Text_index.position index ~offset:!offset in
      equal_int ~expected:!line point.#line;
      equal_int ~expected:!character point.#character;
      equal_int ~expected:!offset
        (Text_index.byte_offset index ~line:!line ~character:!character);
      if !offset = String.length text then incr offset
      else
        let decoded = String.get_utf_8_uchar text !offset in
        let scalar = Uchar.to_int (Uchar.utf_decode_uchar decoded) in
        if scalar = 10 then (
          incr line;
          character := 0)
        else character := !character + if scalar > 0xffff then 2 else 1;
        offset := !offset + Uchar.utf_decode_length decoded
    done
  done

let invalid_positions_and_limits_fail_before_mutation () =
  let index = create "" in
  List.iter
    (fun offset ->
      invalid_argument (fun () ->
          let _ = Text_index.position index ~offset in
          ()))
    [ -1; 1; max_int ];
  List.iter
    (fun (line, character) ->
      invalid_argument (fun () ->
          ignore (Text_index.byte_offset index ~line ~character)))
    [ (-1, 0); (1, 0); (0, -1); (0, max_int) ];
  raises ~expected:"line budget exhaustion"
    ~matches:(function Text_index.Resource_exhausted -> true | _ -> false)
    (fun () -> ignore (Text_index.create ~max_lines:1 (Source.of_string "\n")));
  let malformed = create "\xff" in
  equal_int ~expected:1 (Text_index.byte_offset malformed ~line:0 ~character:1)

let position_queries_do_not_allocate_per_operation () =
  let index = create (String.make 4096 'a' ^ "😀") in
  Gc.full_major ();
  let before = Gc.allocated_bytes () in
  let checksum = ref 0 in
  for _ = 1 to 100000 do
    let point = Text_index.position index ~offset:4100 in
    checksum :=
      !checksum
      + Text_index.byte_offset index ~line:point.#line
          ~character:point.#character
  done;
  let allocated = Gc.allocated_bytes () -. before in
  equal_int ~expected:410000000 !checksum;
  if allocated > 512. then
    failf "position queries allocated %.0f bytes" allocated

let () =
  run "text_index"
    [
      case "positions cover Unicode, CRLF, and empty lines"
        positions_cover_unicode_crlf_and_empty_lines;
      case "checkpoints round-trip at every byte alignment"
        checkpoints_round_trip_across_every_byte_alignment;
      case "arbitrary boundaries match standard Unicode decoding"
        arbitrary_boundaries_agree_with_standard_unicode_decoding;
      case "invalid positions and limits fail safely"
        invalid_positions_and_limits_fail_before_mutation;
      case "position queries do not allocate per operation"
        position_queries_do_not_allocate_per_operation;
    ]
