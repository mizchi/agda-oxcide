type solution = { token : int; replacement : string }

type t = {
  checked : Check.t;
  solutions : solution list;
  remaining_search : int;
}

exception Search_limit

let fresh names =
  let rec choose suffix =
    let name = "x" ^ string_of_int (List.length names) ^ suffix in
    if
      List.exists
        (function Some current -> current = name | None -> false)
        names
    then choose (suffix ^ "'")
    else name
  in
  choose ""

let spend remaining =
  if !remaining = 0 then raise Search_limit else decr remaining

let rec synthesize remaining expected names =
  spend remaining;
  let rec assumption index seen = function
    | [] -> None
    | name :: rest -> (
        spend remaining;
        match name with
        | Some name
          when (not (List.mem name seen))
               && Kernel.accepts expected (Kernel.Var index) ->
            Some (Kernel.Var index)
        | _ ->
            assumption (index + 1)
              (match name with None -> seen | Some name -> name :: seen)
              rest)
  in
  match assumption 0 [] names with
  | Some term -> Some term
  | None -> (
      match Kernel.visibility expected with
      | None -> None
      | Some visibility ->
          let name = fresh names in
          Option.map
            (fun body -> Kernel.Lam (visibility, body))
            (synthesize remaining (Kernel.enter expected) (Some name :: names)))

let render names term =
  let builder = Builder.create ~initial_capacity:128 ~limit:(1024 * 1024) in
  let append text =
    if String.length text > (1024 * 1024) - Builder.length builder then
      raise Search_limit;
    Builder.append builder text
  in
  let rec print names = function
    | Kernel.Var index -> (
        match List.nth_opt names index with
        | Some (Some name) -> append name
        | _ -> raise Search_limit)
    | Kernel.Lam (visibility, body) ->
        let name = fresh names in
        append "λ ";
        if visibility = Kernel.Implicit then append "{";
        append name;
        if visibility = Kernel.Implicit then append "}";
        append " → ";
        print (Some name :: names) body
    | _ -> raise Search_limit
  in
  print names term;
  Builder.contents builder

let search ?(max_search = 4096) ?(max_goals = 64) check =
  if max_search < 0 || max_goals < 0 then
    invalid_arg "Prover.run: negative limit";
  let remaining = ref max_search in
  let pending = ref [] in
  let goals = ref 0 in
  let solve expected names (expression : Surface.expression) =
    if !goals = max_goals then raise Search_limit;
    incr goals;
    match synthesize remaining expected names with
    | None -> None
    | Some term ->
        pending := (expression.first, names, term) :: !pending;
        Some term
  in
  try
    match check solve with
    | Error diagnostic -> Error diagnostic
    | Ok checked ->
        let solutions =
          List.rev_map
            (fun (token, names, term) ->
              { token; replacement = render names term })
            !pending
        in
        Ok { checked; solutions; remaining_search = !remaining }
  with Search_limit ->
    Error
      {
        Check.kind = Check.Resource;
        start = 0;
        length = 0;
        line = 1;
        column = 1;
        message = "proof search or output budget exhausted";
      }

let run ?max_bytes ?max_steps ?max_search ?max_goals source =
  search ?max_search ?max_goals (fun solve ->
      Check.run ?max_bytes ?max_steps ~solve source)

let from_surface ?max_steps ?max_search ?max_goals syntax =
  search ?max_search ?max_goals (fun solve ->
      Check.from_surface ?max_steps ~solve syntax)
