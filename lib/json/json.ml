type t =
  | Null
  | Bool of bool
  | Number of string
  | String of string
  | Array of t list
  | Object of (string * t) list

type error = { offset : int; message : string }

exception Error of error
exception Resource_exhausted
exception Duplicate_member of string

let null = Null
let bool value = Bool value
let int value = Number (string_of_int value)
let string value = String value
let array values = Array values
let object_ fields = Object fields

let limits max_bytes max_nodes max_depth =
  if max_bytes < 0 || max_nodes < 0 || max_depth < 0 then
    invalid_arg "Json: negative limit"

type reader = {
  text : string;
  length : int;
  scratch : bytes;
  mutable offset : int;
  mutable remaining : int;
}

let fail reader message = raise (Error { offset = reader.offset; message })

let peek reader =
  if reader.offset = reader.length then '\000' else reader.text.[reader.offset]

let space reader =
  while
    match peek reader with ' ' | '\t' | '\n' | '\r' -> true | _ -> false
  do
    reader.offset <- reader.offset + 1
  done

let expect reader byte =
  if reader.offset = reader.length || peek reader <> byte then
    fail reader "unexpected JSON byte";
  reader.offset <- reader.offset + 1

let spend reader =
  if reader.remaining = 0 then raise Resource_exhausted;
  reader.remaining <- reader.remaining - 1

let hex reader =
  if reader.offset = reader.length then fail reader "truncated Unicode escape";
  let value =
    match reader.text.[reader.offset] with
    | '0' .. '9' as byte -> Char.code byte - 48
    | 'a' .. 'f' as byte -> Char.code byte - 87
    | 'A' .. 'F' as byte -> Char.code byte - 55
    | _ -> fail reader "invalid Unicode escape"
  in
  reader.offset <- reader.offset + 1;
  value

let utf16 reader =
  let value = ref 0 in
  for _ = 1 to 4 do
    value := (!value lsl 4) lor hex reader
  done;
  !value

let escaped_scalar reader =
  if reader.offset = reader.length then fail reader "truncated string escape";
  let byte = reader.text.[reader.offset] in
  reader.offset <- reader.offset + 1;
  match byte with
  | '"' -> 34
  | '\\' -> 92
  | '/' -> 47
  | 'b' -> 8
  | 'f' -> 12
  | 'n' -> 10
  | 'r' -> 13
  | 't' -> 9
  | 'u' ->
      let first = utf16 reader in
      if first >= 0xd800 && first <= 0xdbff then (
        expect reader '\\';
        expect reader 'u';
        let second = utf16 reader in
        if second < 0xdc00 || second > 0xdfff then
          fail reader "expected low surrogate";
        0x10000 + ((first - 0xd800) lsl 10) + second - 0xdc00)
      else if first >= 0xdc00 && first <= 0xdfff then
        fail reader "unpaired low surrogate"
      else first
  | _ -> fail reader "invalid string escape"

let read_string reader =
  expect reader '"';
  let first = reader.offset in
  let segment = ref first in
  let decoded = ref None in
  let finished = ref false in
  while not !finished do
    if reader.offset = reader.length then fail reader "unterminated string";
    match peek reader with
    | '"' -> finished := true
    | '\\' ->
        let builder =
          match !decoded with
          | Some builder -> builder
          | None ->
              let builder =
                Builder.create ~initial_capacity:(min 128 reader.length)
                  ~limit:reader.length
              in
              decoded := Some builder;
              builder
        in
        Builder.append_slice builder reader.text ~start:!segment
          ~length:(reader.offset - !segment);
        reader.offset <- reader.offset + 1;
        let scalar = escaped_scalar reader in
        let length = Utf8.encode_into reader.scratch ~offset:0 scalar in
        Builder.append_bytes_slice builder reader.scratch ~start:0 ~length;
        segment := reader.offset
    | byte when Char.code byte < 32 -> fail reader "unescaped control byte"
    | byte when Char.code byte < 128 -> reader.offset <- reader.offset + 1
    | _ ->
        let decoded = Utf8.decode reader.text ~offset:reader.offset in
        if decoded.#scalar < 0 then fail reader "invalid UTF-8 string";
        reader.offset <- reader.offset + decoded.#width
  done;
  let text =
    match !decoded with
    | None -> String.sub reader.text first (reader.offset - first)
    | Some builder ->
        Builder.append_slice builder reader.text ~start:!segment
          ~length:(reader.offset - !segment);
        Builder.contents builder
  in
  reader.offset <- reader.offset + 1;
  text

let digit = function '0' .. '9' -> true | _ -> false

let digits reader =
  if not (digit (peek reader)) then fail reader "expected decimal digit";
  while digit (peek reader) do
    reader.offset <- reader.offset + 1
  done

let number reader =
  let first = reader.offset in
  if peek reader = '-' then reader.offset <- reader.offset + 1;
  if peek reader = '0' then reader.offset <- reader.offset + 1
  else (
    (match peek reader with
    | '1' .. '9' -> ()
    | _ -> fail reader "expected number");
    digits reader);
  if peek reader = '.' then (
    reader.offset <- reader.offset + 1;
    digits reader);
  if peek reader = 'e' || peek reader = 'E' then (
    reader.offset <- reader.offset + 1;
    if peek reader = '+' || peek reader = '-' then
      reader.offset <- reader.offset + 1;
    digits reader);
  Number (String.sub reader.text first (reader.offset - first))

let literal reader text value =
  String.iter (expect reader) text;
  value

let parse ?(max_bytes = 16 * 1024 * 1024) ?(max_nodes = 100_000)
    ?(max_depth = 128) text =
  limits max_bytes max_nodes max_depth;
  if String.length text > max_bytes then raise Resource_exhausted;
  let reader =
    {
      text;
      length = String.length text;
      offset = 0;
      remaining = max_nodes;
      scratch = Bytes.create 4;
    }
  in
  let rec value depth =
    if depth > max_depth then raise Resource_exhausted;
    spend reader;
    space reader;
    match peek reader with
    | 'n' -> literal reader "null" Null
    | 't' -> literal reader "true" (Bool true)
    | 'f' -> literal reader "false" (Bool false)
    | '"' -> String (read_string reader)
    | '-' | '0' .. '9' -> number reader
    | '[' ->
        reader.offset <- reader.offset + 1;
        space reader;
        let rec elements pending =
          let element = value (depth + 1) in
          space reader;
          match peek reader with
          | ']' ->
              reader.offset <- reader.offset + 1;
              Array (List.rev (element :: pending))
          | ',' ->
              reader.offset <- reader.offset + 1;
              elements (element :: pending)
          | _ -> fail reader "expected array separator"
        in
        if peek reader = ']' then (
          reader.offset <- reader.offset + 1;
          Array [])
        else elements []
    | '{' ->
        reader.offset <- reader.offset + 1;
        space reader;
        let rec fields pending =
          space reader;
          spend reader;
          let name = read_string reader in
          space reader;
          expect reader ':';
          let field = value (depth + 1) in
          space reader;
          match peek reader with
          | '}' ->
              reader.offset <- reader.offset + 1;
              Object (List.rev ((name, field) :: pending))
          | ',' ->
              reader.offset <- reader.offset + 1;
              fields ((name, field) :: pending)
          | _ -> fail reader "expected object separator"
        in
        if peek reader = '}' then (
          reader.offset <- reader.offset + 1;
          Object [])
        else fields []
    | _ -> fail reader "expected JSON value"
  in
  let result = value 0 in
  space reader;
  if reader.offset <> reader.length then fail reader "trailing JSON bytes";
  result

let render ?(max_bytes = 16 * 1024 * 1024) ?(max_nodes = 100_000)
    ?(max_depth = 128) root =
  limits max_bytes max_nodes max_depth;
  let output =
    Builder.create ~initial_capacity:(min 256 max_bytes) ~limit:max_bytes
  in
  let scratch = Bytes.of_string "\\u0000" in
  let remaining = ref max_nodes in
  let spend () =
    if !remaining = 0 then raise Resource_exhausted;
    decr remaining
  in
  let append text =
    if String.length text > max_bytes - Builder.length output then
      raise Resource_exhausted;
    Builder.append output text
  in
  let slice text start length =
    if length > max_bytes - Builder.length output then raise Resource_exhausted;
    Builder.append_slice output text ~start ~length
  in
  let quoted text =
    if not (Utf8.valid text) then
      raise (Error { offset = 0; message = "invalid UTF-8 string" });
    append "\"";
    let segment = ref 0 in
    String.iteri
      (fun offset byte ->
        if byte = '"' || byte = '\\' || Char.code byte < 32 then (
          slice text !segment (offset - !segment);
          (match byte with
          | '"' -> append "\\\""
          | '\\' -> append "\\\\"
          | '\b' -> append "\\b"
          | '\012' -> append "\\f"
          | '\n' -> append "\\n"
          | '\r' -> append "\\r"
          | '\t' -> append "\\t"
          | _ ->
              let hex = "0123456789abcdef" in
              Bytes.set scratch 4 hex.[Char.code byte lsr 4];
              Bytes.set scratch 5 hex.[Char.code byte land 15];
              if 6 > max_bytes - Builder.length output then
                raise Resource_exhausted;
              Builder.append_bytes_slice output scratch ~start:0 ~length:6);
          segment := offset + 1))
      text;
    slice text !segment (String.length text - !segment);
    append "\""
  in
  let rec emit depth value =
    if depth > max_depth then raise Resource_exhausted;
    spend ();
    match value with
    | Null -> append "null"
    | Bool value -> append (if value then "true" else "false")
    | Number text -> append text
    | String text -> quoted text
    | Array values ->
        append "[";
        let first = ref true in
        List.iter
          (fun value ->
            if not !first then append ",";
            first := false;
            emit (depth + 1) value)
          values;
        append "]"
    | Object fields ->
        append "{";
        let first = ref true in
        List.iter
          (fun (name, value) ->
            spend ();
            if not !first then append ",";
            first := false;
            quoted name;
            append ":";
            emit (depth + 1) value)
          fields;
        append "}"
  in
  emit 0 root;
  Builder.contents output

let member ?(max_fields = 100_000) value name =
  if max_fields < 0 then invalid_arg "Json.member: negative limit";
  match value with
  | Object fields ->
      let rec find remaining found = function
        | [] -> found
        | (key, value) :: rest ->
            if remaining = 0 then raise Resource_exhausted;
            let found =
              if key <> name then found
              else
                match found with
                | None -> Some value
                | Some _ -> raise (Duplicate_member name)
            in
            find (remaining - 1) found rest
      in
      find max_fields None fields
  | _ -> None

let integer = function
  | Number text when String.length text <= 20 ->
      if
        String.contains text '.' || String.contains text 'e'
        || String.contains text 'E'
      then None
      else int_of_string_opt text
  | _ -> None
