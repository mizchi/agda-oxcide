open Test_support

let every_unicode_scalar_agrees_with_the_standard_encoder () =
  let buffer = Bytes.create 4 in
  let encoded = Bytes.create 4 in
  for scalar = 0 to 0x10ffff do
    if Uchar.is_valid scalar then (
      let width = Bytes.set_utf_8_uchar buffer 0 (Uchar.of_int scalar) in
      equal_int ~expected:width (Utf8.encode_into encoded ~offset:0 scalar);
      for index = 0 to width - 1 do
        require
          (Bytes.get encoded index = Bytes.get buffer index)
          "owned encoder differs from the standard encoder"
      done;
      let text = Bytes.sub_string buffer 0 width in
      let decoded = Utf8.decode text ~offset:0 in
      equal_int ~expected:scalar decoded.#scalar;
      equal_int ~expected:width decoded.#width)
    else
      invalid_argument (fun () ->
          ignore (Utf8.encode_into encoded ~offset:0 scalar))
  done

let malformed_sequences_never_become_scalars () =
  List.iter
    (fun text ->
      require (not (Utf8.valid text)) "malformed UTF-8 was accepted";
      let decoded = Utf8.decode text ~offset:0 in
      equal_int ~expected:(-1) decoded.#scalar;
      equal_int ~expected:1 decoded.#width)
    [
      "\x80";
      "\xc0\x80";
      "\xc1\xbf";
      "\xc2";
      "\xe0\x80\x80";
      "\xed\xa0\x80";
      "\xf0\x80\x80\x80";
      "\xf4\x90\x80\x80";
      "\xf5\x80\x80\x80";
      "\xff";
      "\xe2\x82";
      "\xf0\x90\x80";
    ]

let byte_sequences_agree_with_the_standard_decoder () =
  let random = Random.State.make [| 0x3629 |] in
  for _ = 1 to 20000 do
    let text =
      String.init
        (1 + Random.State.int random 8)
        (fun _ -> Char.chr (Random.State.int random 256))
    in
    for offset = 0 to String.length text - 1 do
      let expected = String.get_utf_8_uchar text offset in
      let actual = Utf8.decode text ~offset in
      if Uchar.utf_decode_is_valid expected then (
        equal_int
          ~expected:(Uchar.to_int (Uchar.utf_decode_uchar expected))
          actual.#scalar;
        equal_int ~expected:(Uchar.utf_decode_length expected) actual.#width)
      else equal_int ~expected:(-1) actual.#scalar
    done
  done

let whitespace_and_boundaries_are_explicit () =
  require (Utf8.valid "") "empty input is invalid";
  require (Utf8.valid "Agda λ → ∀\000") "valid input was rejected";
  List.iter
    (fun scalar -> require (Utf8.is_space scalar) "a space was missed")
    [ 9; 10; 13; 32; 0xa0; 0x2003; 0x2028; 0x3000 ];
  List.iter
    (fun scalar -> require (not (Utf8.is_space scalar)) "a non-space matched")
    [ -1; 0; 0x41; 0x200b; 0x10ffff ];
  List.iter
    (fun offset ->
      invalid_argument (fun () ->
          let _ = Utf8.decode "a" ~offset in
          ()))
    [ -1; 1; min_int; max_int ]

let rejected_encoding_preserves_the_destination () =
  let output = Bytes.of_string "sentinel" in
  List.iter
    (fun scalar ->
      invalid_argument (fun () ->
          ignore (Utf8.encode_into output ~offset:0 scalar));
      equal_string ~expected:"sentinel" (Bytes.to_string output))
    [ -1; 0xd800; 0xdfff; 0x110000; max_int ];
  List.iter
    (fun offset ->
      invalid_argument (fun () ->
          ignore (Utf8.encode_into output ~offset 0x10ffff));
      equal_string ~expected:"sentinel" (Bytes.to_string output))
    [ -1; 7; max_int ]

let () =
  run "utf8"
    [
      case "every Unicode scalar agrees with the standard encoder"
        every_unicode_scalar_agrees_with_the_standard_encoder;
      case "malformed sequences are rejected one byte at a time"
        malformed_sequences_never_become_scalars;
      case "20,000 byte sequences agree with the standard decoder"
        byte_sequences_agree_with_the_standard_decoder;
      case "whitespace and boundaries are explicit"
        whitespace_and_boundaries_are_explicit;
      case "rejected encoding preserves the destination"
        rejected_encoding_preserves_the_destination;
    ]
