open Agx_core

let require condition message = if not condition then failwith message

let reference_replace source start removed inserted =
  String.sub source 0 start ^ inserted
  ^ String.sub source (start + removed) (String.length source - start - removed)

let () =
  let cases = ref 0 in
  List.iter
    (fun source ->
      let snapshot = Source.of_string source in
      let size = String.length source in
      for start = -1 to size + 1 do
        for removed = -1 to size + 1 do
          let valid =
            start >= 0 && removed >= 0 && start <= size
            && removed <= size - start
          in
          require
            (Option.is_some (Source.slice snapshot ~start ~length:removed)
            = valid)
            "slice range validation";
          List.iter
            (fun inserted ->
              incr cases;
              match
                (Source.replace snapshot ~start ~removed ~inserted, valid)
              with
              | Error Source.Invalid_range, false -> ()
              | Ok edited, true ->
                  require
                    (Source.text edited
                    = reference_replace source start removed inserted)
                    "replacement disagrees with sequence specification";
                  require (Source.text snapshot = source) "old snapshot changed";
                  require
                    (Source.equal_slice edited ~start:0 edited ~other_start:0
                       ~length:(Source.length edited))
                    "reflexive slice equality"
              | _ -> failwith "replacement range validation")
            [ ""; "x"; "\000"; "λ"; "\255\128" ]
        done
      done;
      match Source.replace snapshot ~start:size ~removed:0 ~inserted:"" with
      | Ok same -> require (same == snapshot) "no-op lost snapshot identity"
      | Error _ -> failwith "valid no-op rejected")
    [ ""; "a"; "abc"; "\000\255"; "α → β"; "a\r\nb\n" ];
  let source = Source.of_string "abc" in
  List.iter
    (fun (start, removed) ->
      require
        (Source.replace source ~start ~removed ~inserted:""
        = Error Source.Invalid_range)
        "overflowing range accepted")
    [ (max_int, 1); (1, max_int); (min_int, 0); (0, min_int) ];
  require
    (not (Source.equal_slice source ~start:0 source ~other_start:1 ~length:3))
    "invalid equality range";
  require
    (not
       (Source.equal_slice source ~start:0 (Source.of_string "abd")
          ~other_start:0 ~length:3))
    "unequal slices";
  Printf.printf "source: %d replacement cases passed\n" !cases
