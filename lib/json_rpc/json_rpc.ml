exception Framing_error of string
exception Invalid_request

let fail message = raise (Framing_error message)

let validate_content_type value =
  let parts = String.split_on_char ';' (String.lowercase_ascii value) in
  List.iter
    (fun parameter ->
      match String.split_on_char '=' parameter with
      | [ name; value ] when String.trim name = "charset" ->
          let value = String.trim value in
          let value =
            if
              String.length value >= 2
              && value.[0] = '"'
              && value.[String.length value - 1] = '"'
            then String.sub value 1 (String.length value - 2)
            else value
          in
          if value <> "utf-8" && value <> "utf8" then
            fail "unsupported message character encoding"
      | _ -> ())
    (match parts with [] -> [] | _ :: parameters -> parameters)

let read ?(max_bytes = 16 * 1024 * 1024) channel =
  if max_bytes < 0 then invalid_arg "Json_rpc.read: negative limit";
  let header = Bytes.create 8192 in
  let consumed = ref 0 in
  let line () =
    let length = ref 0 in
    let complete = ref false in
    while not !complete do
      if !consumed = 8192 then fail "message header byte budget exhausted";
      let byte =
        try input_char channel
        with End_of_file ->
          if !consumed = 0 then raise End_of_file
          else fail "truncated message header"
      in
      incr consumed;
      if !length > 0 && Bytes.get header (!length - 1) = '\r' && byte <> '\n'
      then fail "bare carriage return in message header";
      if byte = '\n' then (
        if !length = 0 || Bytes.get header (!length - 1) <> '\r' then
          fail "message headers require CRLF";
        decr length;
        complete := true)
      else (
        if
          byte <> '\r' && byte <> '\t'
          && (Char.code byte < 32 || Char.code byte > 126)
        then fail "invalid message header byte";
        Bytes.set header !length byte;
        incr length)
    done;
    Bytes.sub_string header 0 !length
  in
  let length_value text =
    let text = String.trim text in
    if text = "" then fail "empty Content-Length";
    let length = ref 0 in
    String.iter
      (fun byte ->
        if byte < '0' || byte > '9' then fail "invalid Content-Length";
        let digit = Char.code byte - 48 in
        if
          !length > max_bytes / 10
          || (!length = max_bytes / 10 && digit > max_bytes mod 10)
        then fail "message body byte budget exhausted";
        length := (!length * 10) + digit)
      text;
    !length
  in
  let rec headers count length content_type text =
    if text = "" then length
    else (
      if count = 32 then fail "message header field budget exhausted";
      let colon =
        match String.index_opt text ':' with
        | Some offset when offset > 0 -> offset
        | _ -> fail "invalid message header field"
      in
      let name = String.lowercase_ascii (String.sub text 0 colon) in
      let value =
        String.sub text (colon + 1) (String.length text - colon - 1)
      in
      let length, content_type =
        match name with
        | "content-length" ->
            if Option.is_some length then fail "duplicate Content-Length";
            (Some (length_value value), content_type)
        | "content-type" ->
            if content_type then fail "duplicate Content-Type";
            validate_content_type value;
            (length, true)
        | _ -> (length, content_type)
      in
      headers (count + 1) length content_type (line ()))
  in
  match line () with
  | exception End_of_file -> None
  | first ->
      let length =
        match headers 0 None false first with
        | Some length -> length
        | None -> fail "missing Content-Length"
      in
      let body = Bytes.create length in
      let offset = ref 0 in
      while !offset < length do
        let count = input channel body !offset (length - !offset) in
        if count = 0 then fail "truncated message body";
        offset := !offset + count
      done;
      Some (Bytes.unsafe_to_string body)

let write ?(max_bytes = 16 * 1024 * 1024) channel body =
  if max_bytes < 0 then invalid_arg "Json_rpc.write: negative limit";
  if String.length body > max_bytes then
    fail "message body byte budget exhausted";
  Printf.fprintf channel "Content-Length: %d\r\n\r\n" (String.length body);
  output_string channel body;
  flush channel

type request = { id : Json.t option; method_ : string; params : Json.t option }

let request value =
  try
    (match value with Json.Object _ -> () | _ -> raise Invalid_request);
    (match Json.member value "jsonrpc" with
    | Some (Json.String "2.0") -> ()
    | _ -> raise Invalid_request);
    let id = Json.member value "id" in
    (match id with
    | None | Some (Json.Null | Json.String _ | Json.Number _) -> ()
    | _ -> raise Invalid_request);
    let method_ =
      match Json.member value "method" with
      | Some (Json.String text) -> text
      | _ -> raise Invalid_request
    in
    let params = Json.member value "params" in
    (match params with
    | None | Some (Json.Object _ | Json.Array _) -> ()
    | _ -> raise Invalid_request);
    { id; method_; params }
  with Json.Duplicate_member _ -> raise Invalid_request

let envelope fields = Json.object_ (("jsonrpc", Json.string "2.0") :: fields)
let response ~id result = envelope [ ("id", id); ("result", result) ]

let error ~id ~code message =
  envelope
    [
      ("id", id);
      ( "error",
        Json.object_
          [ ("code", Json.int code); ("message", Json.string message) ] );
    ]

let notification ~method_ params =
  (match params with
  | Json.Object _ | Json.Array _ -> ()
  | _ -> invalid_arg "Json_rpc.notification: expected structured parameters");
  envelope [ ("method", Json.string method_); ("params", params) ]
