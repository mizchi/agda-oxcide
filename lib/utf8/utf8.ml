type decoded = #{ scalar : int; width : int }

let[@inline always] byte text index = Char.code (String.unsafe_get text index)
let[@inline always] continuation byte = byte land 0xc0 = 0x80

let[@zero_alloc] decode text ~offset =
  if offset < 0 || offset >= String.length text then
    invalid_arg "Utf8.decode: offset outside input";
  let first = byte text offset in
  if first < 0x80 then #{ scalar = first; width = 1 }
  else if first >= 0xc2 && first <= 0xdf && String.length text - offset >= 2
  then
    let second = byte text (offset + 1) in
    if continuation second then
      #{ scalar = ((first land 0x1f) lsl 6) lor (second land 0x3f); width = 2 }
    else #{ scalar = -1; width = 1 }
  else if first >= 0xe0 && first <= 0xef && String.length text - offset >= 3
  then
    let second = byte text (offset + 1) in
    let third = byte text (offset + 2) in
    if
      continuation second && continuation third
      && (first <> 0xe0 || second >= 0xa0)
      && (first <> 0xed || second < 0xa0)
    then
      #{
         scalar =
           ((first land 0xf) lsl 12)
           lor ((second land 0x3f) lsl 6)
           lor (third land 0x3f);
         width = 3;
       }
    else #{ scalar = -1; width = 1 }
  else if first >= 0xf0 && first <= 0xf4 && String.length text - offset >= 4
  then
    let second = byte text (offset + 1) in
    let third = byte text (offset + 2) in
    let fourth = byte text (offset + 3) in
    if
      continuation second && continuation third && continuation fourth
      && (first <> 0xf0 || second >= 0x90)
      && (first <> 0xf4 || second < 0x90)
    then
      #{
         scalar =
           ((first land 7) lsl 18)
           lor ((second land 0x3f) lsl 12)
           lor ((third land 0x3f) lsl 6)
           lor (fourth land 0x3f);
         width = 4;
       }
    else #{ scalar = -1; width = 1 }
  else #{ scalar = -1; width = 1 }

let[@zero_alloc] is_space = function
  | 0x09 | 0x0a | 0x0b | 0x0c | 0x0d | 0x20 | 0x85 | 0xa0 | 0x1680 | 0x2000
  | 0x2001 | 0x2002 | 0x2003 | 0x2004 | 0x2005 | 0x2006 | 0x2007 | 0x2008
  | 0x2009 | 0x200a | 0x2028 | 0x2029 | 0x202f | 0x205f | 0x3000 ->
      true
  | _ -> false

let[@zero_alloc] valid text =
  let position = ref 0 in
  let accepted = ref true in
  while !accepted && !position < String.length text do
    let scalar = decode text ~offset:!position in
    if scalar.#scalar < 0 then accepted := false
    else position := !position + scalar.#width
  done;
  !accepted

let[@zero_alloc] encode_into output ~offset scalar =
  if scalar < 0 || scalar > 0x10ffff || (scalar >= 0xd800 && scalar <= 0xdfff)
  then invalid_arg "Utf8.encode_into: invalid scalar";
  let width =
    if scalar < 0x80 then 1
    else if scalar < 0x800 then 2
    else if scalar < 0x10000 then 3
    else 4
  in
  if
    offset < 0
    || offset > Bytes.length output
    || width > Bytes.length output - offset
  then invalid_arg "Utf8.encode_into: output range";
  (if width = 1 then Bytes.unsafe_set output offset (Char.unsafe_chr scalar)
   else
     let leading =
       if width = 2 then 0xc0 lor (scalar lsr 6)
       else if width = 3 then 0xe0 lor (scalar lsr 12)
       else 0xf0 lor (scalar lsr 18)
     in
     Bytes.unsafe_set output offset (Char.unsafe_chr leading);
     for index = 1 to width - 1 do
       let shift = (width - index - 1) * 6 in
       Bytes.unsafe_set output (offset + index)
         (Char.unsafe_chr (0x80 lor ((scalar lsr shift) land 0x3f)))
     done);
  width
