open Test_support

let with_input text action =
  let path = Filename.temp_file "agx_rpc_" ".bin" in
  Fun.protect
    ~finally:(fun () -> Sys.remove path)
    (fun () ->
      Out_channel.with_open_bin path (fun channel -> output_string channel text);
      In_channel.with_open_bin path action)

let rejects text =
  raises ~expected:"invalid message framing"
    ~matches:(function Json_rpc.Framing_error _ -> true | _ -> false)
    (fun () -> with_input text (fun channel -> ignore (Json_rpc.read channel)))

let frames_preserve_unicode_bytes_and_boundaries () =
  with_input "Content-Length: 6\r\n\r\nλ😀Content-Length: 0\r\n\r\n"
    (fun channel ->
      equal_string ~expected:"λ😀" (Option.get (Json_rpc.read channel));
      equal_string ~expected:"" (Option.get (Json_rpc.read channel));
      require (Json_rpc.read channel = None) "clean EOF was not a boundary");
  with_input
    "content-length: 4\r\n\
     Content-Type: application/vscode-jsonrpc; charset=utf8\r\n\
     \r\n\
     null" (fun channel ->
      equal_string ~expected:"null" (Option.get (Json_rpc.read channel)))

let malformed_truncated_and_ambiguous_headers_fail () =
  List.iter rejects
    [
      "Content-Length: 1\n\n0";
      "\r\n";
      "Content-Length: -1\r\n\r\n";
      "Content-Length: +1\r\n\r\n";
      "Content-Length: 1.0\r\n\r\n";
      "Content-Length: 1\r\ncontent-length: 1\r\n\r\n0";
      "Content-Length: 99999999999999999999999999999\r\n\r\n";
      "Content-Length: 1\r\n\
       Content-Type: application/vscode-jsonrpc; charset=utf-16\r\n\
       \r\n\
       0";
      "Content-Length: 2\r\n\r\n0";
      "Content-Length:\r4\r\n\r\nnull";
      "X: " ^ String.make 8192 'a';
    ];
  let frame = "Content-Length: 4\r\n\r\nnull" in
  for length = 1 to String.length frame - 1 do
    rejects (String.sub frame 0 length)
  done;
  rejects (String.concat "" (List.init 33 (fun _ -> "X: y\r\n")) ^ "\r\n")

let output_and_input_quotas_count_bytes () =
  with_input "Content-Length: 4\r\n\r\nnull" (fun channel ->
      raises ~expected:"body cap before allocation"
        ~matches:(function Json_rpc.Framing_error _ -> true | _ -> false)
        (fun () -> ignore (Json_rpc.read ~max_bytes:3 channel)));
  let path = Filename.temp_file "agx_rpc_output_" ".bin" in
  Fun.protect
    ~finally:(fun () -> Sys.remove path)
    (fun () ->
      Out_channel.with_open_bin path (fun channel ->
          Json_rpc.write channel "λ😀");
      In_channel.with_open_bin path (fun channel ->
          equal_string ~expected:"Content-Length: 6\r\n\r\nλ😀"
            (In_channel.input_all channel)))

let envelopes_preserve_ids_and_refuse_conflicting_fields () =
  let text =
    "{\"jsonrpc\":\"2.0\",\"id\":123456789012345678901234567890,\"method\":\"hello\"}"
  in
  let request = Json_rpc.request (Json.parse text) in
  equal_string ~expected:"hello" request.method_;
  let response = Json_rpc.response ~id:(Option.get request.id) Json.null in
  equal_string ~expected:"123456789012345678901234567890"
    (Json.render (Option.get (Json.member response "id")))

let notifications_and_invalid_requests_are_distinct () =
  let note =
    Json_rpc.request (Json_rpc.notification ~method_:"hello" (Json.object_ []))
  in
  require (note.id = None) "notification gained a response ID";
  List.iter
    (fun text ->
      raises ~expected:"invalid JSON-RPC request"
        ~matches:(function Json_rpc.Invalid_request -> true | _ -> false)
        (fun () -> ignore (Json_rpc.request (Json.parse text))))
    [
      "[]";
      "{}";
      "{\"jsonrpc\":\"1.0\",\"method\":\"x\"}";
      "{\"jsonrpc\":\"2.0\",\"method\":\"x\",\"id\":true}";
      "{\"jsonrpc\":\"2.0\",\"method\":\"x\",\"method\":\"y\"}";
      "{\"jsonrpc\":\"2.0\",\"method\":\"x\",\"params\":null}";
    ]

let () =
  run "json_rpc"
    [
      case "frames preserve Unicode byte lengths and boundaries"
        frames_preserve_unicode_bytes_and_boundaries;
      case "malformed, truncated, and ambiguous frames fail"
        malformed_truncated_and_ambiguous_headers_fail;
      case "input and output quotas count bytes"
        output_and_input_quotas_count_bytes;
      case "envelopes preserve arbitrary numeric IDs"
        envelopes_preserve_ids_and_refuse_conflicting_fields;
      case "notifications and invalid requests stay distinct"
        notifications_and_invalid_requests_are_distinct;
    ]
