open Test_support

let source_examples = [ ""; "a"; "abc"; "\000\255"; "α → β"; "a\r\nb\n" ]
let inserted_examples = [ ""; "x"; "\000"; "λ"; "\255\128" ]

let reference_slice bytes ~start ~length =
  try Some (String.sub bytes start length) with Invalid_argument _ -> None

let reference_replacement bytes ~start ~removed ~inserted =
  String.sub bytes 0 start ^ inserted
  ^ String.sub bytes (start + removed) (String.length bytes - start - removed)

let for_each_range bytes exercise =
  let size = String.length bytes in
  for start = -1 to size + 1 do
    for length = -1 to size + 1 do
      exercise ~start ~length
    done
  done

let slices_agree_with_the_byte_sequence () =
  List.iter
    (fun bytes ->
      let snapshot = Source.of_string bytes in
      for_each_range bytes (fun ~start ~length ->
          match
            ( reference_slice bytes ~start ~length,
              Source.slice snapshot ~start ~length )
          with
          | None, None -> ()
          | Some expected, Some actual -> equal_string ~expected actual
          | _ ->
              failf "slice range disagrees: source=%S start=%d length=%d" bytes
                start length))
    source_examples

let replacement_preserves_surrounding_bytes_and_old_snapshots () =
  List.iter
    (fun bytes ->
      let snapshot = Source.of_string bytes in
      for_each_range bytes (fun ~start ~length:removed ->
          let valid =
            Option.is_some (reference_slice bytes ~start ~length:removed)
          in
          List.iter
            (fun inserted ->
              match
                (valid, Source.replace snapshot ~start ~removed ~inserted)
              with
              | false, Error Source.Invalid_range -> ()
              | true, Ok edited ->
                  equal_string
                    ~expected:
                      (reference_replacement bytes ~start ~removed ~inserted)
                    (Source.text edited);
                  equal_string ~expected:bytes (Source.text snapshot)
              | _ ->
                  failf
                    "replacement range disagrees: source=%S start=%d \
                     removed=%d inserted=%S"
                    bytes start removed inserted)
            inserted_examples))
    source_examples

let no_op_edits_preserve_snapshot_identity () =
  List.iter
    (fun bytes ->
      let snapshot = Source.of_string bytes in
      match
        Source.replace snapshot ~start:(String.length bytes) ~removed:0
          ~inserted:""
      with
      | Ok unchanged -> same snapshot unchanged
      | Error _ -> fail "a valid no-op edit was rejected")
    source_examples

let slice_equality_agrees_with_independent_copies () =
  List.iter
    (fun left ->
      List.iter
        (fun right ->
          let left_snapshot = Source.of_string left in
          let right_snapshot = Source.of_string right in
          for left_start = -1 to String.length left + 1 do
            for right_start = -1 to String.length right + 1 do
              for length = -1 to 6 do
                let expected =
                  match
                    ( reference_slice left ~start:left_start ~length,
                      reference_slice right ~start:right_start ~length )
                  with
                  | Some left, Some right -> String.equal left right
                  | _ -> false
                in
                let actual =
                  Source.equal_slice left_snapshot ~start:left_start
                    right_snapshot ~other_start:right_start ~length
                in
                if actual <> expected then
                  failf
                    "slice equality disagrees: left=%S@%d right=%S@%d length=%d"
                    left left_start right right_start length
              done
            done
          done)
        [ ""; "a"; "aba"; "\000\255"; "λ" ])
    [ ""; "a"; "aba"; "\000\255"; "λ" ]

let overflowing_ranges_are_rejected () =
  let snapshot = Source.of_string "abc" in
  List.iter
    (fun (start, removed) ->
      match Source.replace snapshot ~start ~removed ~inserted:"" with
      | Error Source.Invalid_range -> ()
      | _ ->
          failf "overflowing range accepted: start=%d removed=%d" start removed)
    [ (max_int, 1); (1, max_int); (min_int, 0); (0, min_int) ]

let () =
  run "source"
    [
      case "slices agree with the byte sequence"
        slices_agree_with_the_byte_sequence;
      case "replacement preserves surrounding bytes and old snapshots"
        replacement_preserves_surrounding_bytes_and_old_snapshots;
      case "no-op edits preserve identity"
        no_op_edits_preserve_snapshot_identity;
      case "slice equality agrees with independent copies"
        slice_equality_agrees_with_independent_copies;
      case "overflowing ranges are rejected" overflowing_ranges_are_rejected;
    ]
