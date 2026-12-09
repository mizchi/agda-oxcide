type visibility = Explicit | Implicit

type term =
  | Var of int
  | Global of int
  | Sort of int
  | Pi of visibility * term * term
  | Lam of visibility * term
  | App of visibility * term * term

type error =
  | Unbound_variable of int
  | Unknown_global of int
  | Expected_type
  | Cannot_infer_lambda
  | Not_a_function
  | Visibility_mismatch
  | Type_mismatch
  | Invalid_universe

exception Error of error

type resource = Steps | Depth | Globals

exception Resource_exhausted of resource

type value =
  | Universe of int
  | Function of visibility * value * closure
  | Abstraction of visibility * closure
  | Neutral of neutral

and closure = { environment : value list; body : term }
and neutral = Local of int | Apply of visibility * neutral * value

type binding = { type_ : value; value : value; body : term }

type t = {
  mutable remaining : int;
  max_depth : int;
  max_globals : int;
  mutable bindings : binding option array;
  mutable count : int;
}

let create ?(max_steps = 1_000_000) ?(max_depth = 256) ?(max_globals = 100_000)
    () =
  if max_steps < 0 || max_depth < 0 || max_globals < 0 then
    invalid_arg "Typing.create: negative resource limit";
  { remaining = max_steps; max_depth; max_globals; bindings = [||]; count = 0 }

let globals typing = typing.count
let remaining_steps typing = typing.remaining

let tick typing depth =
  if depth > typing.max_depth then raise (Resource_exhausted Depth);
  if typing.remaining = 0 then raise (Resource_exhausted Steps);
  typing.remaining <- typing.remaining - 1

let rec lookup_at values remaining requested =
  match values with
  | value :: _ when remaining = 0 -> value
  | _ :: rest -> lookup_at rest (remaining - 1) requested
  | [] -> raise (Error (Unbound_variable requested))

let lookup values index =
  if index < 0 then raise (Error (Unbound_variable index));
  lookup_at values index index

let binding typing index =
  if index < 0 || index >= typing.count then
    raise (Error (Unknown_global index));
  match typing.bindings.(index) with
  | Some binding -> binding
  | None -> assert false

let same_visibility expected actual =
  if expected <> actual then raise (Error Visibility_mismatch)

let universe = function
  | Universe level -> level
  | _ -> raise (Error Expected_type)

let rec evaluate typing depth environment term =
  tick typing depth;
  match term with
  | Var index -> lookup environment index
  | Global index -> (binding typing index).value
  | Sort level -> Universe level
  | Pi (visibility, domain, body) ->
      Function
        ( visibility,
          evaluate typing (depth + 1) environment domain,
          { environment; body } )
  | Lam (visibility, body) -> Abstraction (visibility, { environment; body })
  | App (visibility, fn, argument) ->
      let fn = evaluate typing (depth + 1) environment fn in
      let argument = evaluate typing (depth + 1) environment argument in
      apply typing (depth + 1) visibility fn argument

and instantiate typing depth closure argument =
  evaluate typing depth (argument :: closure.environment) closure.body

and apply typing depth visibility fn argument =
  tick typing depth;
  match fn with
  | Abstraction (expected, closure) ->
      same_visibility expected visibility;
      instantiate typing (depth + 1) closure argument
  | Neutral neutral -> Neutral (Apply (visibility, neutral, argument))
  | _ -> raise (Error Not_a_function)

let rec convertible typing depth level left right =
  tick typing depth;
  left == right
  ||
  match (left, right) with
  | Universe left, Universe right -> left = right
  | Function (lv, ld, lc), Function (rv, rd, rc) ->
      lv = rv
      && convertible typing (depth + 1) level ld rd
      &&
      let fresh = Neutral (Local level) in
      convertible typing (depth + 1) (level + 1)
        (instantiate typing (depth + 1) lc fresh)
        (instantiate typing (depth + 1) rc fresh)
  | Abstraction (lv, lc), Abstraction (rv, rc) ->
      lv = rv
      &&
      let fresh = Neutral (Local level) in
      convertible typing (depth + 1) (level + 1)
        (instantiate typing (depth + 1) lc fresh)
        (instantiate typing (depth + 1) rc fresh)
  | Abstraction (visibility, closure), other ->
      let fresh = Neutral (Local level) in
      convertible typing (depth + 1) (level + 1)
        (instantiate typing (depth + 1) closure fresh)
        (apply typing (depth + 1) visibility other fresh)
  | other, Abstraction (visibility, closure) ->
      let fresh = Neutral (Local level) in
      convertible typing (depth + 1) (level + 1)
        (apply typing (depth + 1) visibility other fresh)
        (instantiate typing (depth + 1) closure fresh)
  | Neutral left, Neutral right ->
      neutral_equal typing (depth + 1) level left right
  | _ -> false

and neutral_equal typing depth level left right =
  tick typing depth;
  match (left, right) with
  | Local left, Local right -> left = right
  | Apply (lv, lf, la), Apply (rv, rf, ra) ->
      lv = rv
      && neutral_equal typing (depth + 1) level lf rf
      && convertible typing (depth + 1) level la ra
  | _ -> false

let rec infer_value typing depth types environment level term =
  tick typing depth;
  match term with
  | Var index -> lookup types index
  | Global index -> (binding typing index).type_
  | Sort universe ->
      if universe < 0 || universe >= 1024 then raise (Error Invalid_universe);
      Universe (universe + 1)
  | Pi (_, domain, codomain) ->
      let domain_level =
        universe (infer_value typing (depth + 1) types environment level domain)
      in
      let domain_type = evaluate typing (depth + 1) environment domain in
      let fresh = Neutral (Local level) in
      let codomain_level =
        universe
          (infer_value typing (depth + 1) (domain_type :: types)
             (fresh :: environment) (level + 1) codomain)
      in
      Universe (max domain_level codomain_level)
  | Lam _ -> raise (Error Cannot_infer_lambda)
  | App (visibility, fn, argument) -> (
      match infer_value typing (depth + 1) types environment level fn with
      | Function (expected, domain, codomain) ->
          same_visibility expected visibility;
          check_value typing (depth + 1) types environment level argument domain;
          instantiate typing (depth + 1) codomain
            (evaluate typing (depth + 1) environment argument)
      | _ -> raise (Error Not_a_function))

and check_value typing depth types environment level term expected =
  tick typing depth;
  match (term, expected) with
  | Lam (visibility, body), Function (required, domain, codomain) ->
      same_visibility required visibility;
      let fresh = Neutral (Local level) in
      check_value typing (depth + 1) (domain :: types) (fresh :: environment)
        (level + 1) body
        (instantiate typing (depth + 1) codomain fresh)
  | _ ->
      let inferred =
        infer_value typing (depth + 1) types environment level term
      in
      if not (convertible typing (depth + 1) level inferred expected) then
        raise (Error Type_mismatch)

let rec quote typing depth level value =
  tick typing depth;
  match value with
  | Universe universe -> Sort universe
  | Function (visibility, domain, codomain) ->
      let fresh = Neutral (Local level) in
      Pi
        ( visibility,
          quote typing (depth + 1) level domain,
          quote typing (depth + 1) (level + 1)
            (instantiate typing (depth + 1) codomain fresh) )
  | Abstraction (visibility, closure) ->
      Lam
        ( visibility,
          quote typing (depth + 1) (level + 1)
            (instantiate typing (depth + 1) closure (Neutral (Local level))) )
  | Neutral neutral -> quote_neutral typing (depth + 1) level neutral

and quote_neutral typing depth level = function
  | Local local ->
      if local < 0 || local >= level then raise (Error (Unbound_variable local));
      Var (level - local - 1)
  | Apply (visibility, fn, argument) ->
      tick typing depth;
      App
        ( visibility,
          quote_neutral typing (depth + 1) level fn,
          quote typing (depth + 1) level argument )

let validated_type typing type_ =
  ignore (universe (infer_value typing 0 [] [] 0 type_));
  evaluate typing 0 [] type_

type expected = {
  typing : t;
  type_ : value;
  level : int;
  types : value list;
  environment : value list;
}

let prepare typing type_ =
  {
    typing;
    type_ = validated_type typing type_;
    level = 0;
    types = [];
    environment = [];
  }

let locals expected = expected.level

let accepts expected term =
  try
    check_value expected.typing 0 expected.types expected.environment
      expected.level term expected.type_;
    true
  with Error _ -> false

let visibility expected =
  match expected.type_ with
  | Function (visibility, _, _) -> Some visibility
  | _ -> None

let enter expected =
  tick expected.typing expected.level;
  match expected.type_ with
  | Function (_, domain, codomain) ->
      let fresh = Neutral (Local expected.level) in
      {
        expected with
        level = expected.level + 1;
        types = domain :: expected.types;
        environment = fresh :: expected.environment;
        type_ = instantiate expected.typing (expected.level + 1) codomain fresh;
      }
  | _ -> raise (Error Not_a_function)

let check typing ~type_ term =
  check_value typing 0 [] [] 0 term (validated_type typing type_)

let infer typing term = quote typing 0 0 (infer_value typing 0 [] [] 0 term)

let normalize typing ~type_ term =
  check typing ~type_ term;
  quote typing 0 0 (evaluate typing 0 [] term)

let define_prepared expected ~body =
  if expected.level <> 0 then
    invalid_arg "Typing.define_prepared: expected a closed root type";
  let typing = expected.typing in
  if typing.count = typing.max_globals then raise (Resource_exhausted Globals);
  let type_ = expected.type_ in
  check_value typing 0 [] [] 0 body type_;
  let value = evaluate typing 0 [] body in
  if typing.count = Array.length typing.bindings then (
    let capacity = Array.length typing.bindings in
    let added = min (max 8 capacity) (typing.max_globals - capacity) in
    if added > Sys.max_array_length - capacity then
      raise (Resource_exhausted Globals);
    let bindings = Array.make (capacity + added) None in
    Array.blit typing.bindings 0 bindings 0 capacity;
    typing.bindings <- bindings);
  let id = typing.count in
  typing.bindings.(id) <- Some { type_; value; body };
  typing.count <- id + 1;
  id

let define typing ~type_ ~body = define_prepared (prepare typing type_) ~body
let global_type typing index = quote typing 0 0 (binding typing index).type_
let definition typing index = (binding typing index).body

let error_message = function
  | Unbound_variable _ -> "unbound de Bruijn variable"
  | Unknown_global _ -> "unknown or unchecked global"
  | Expected_type -> "expected a type"
  | Cannot_infer_lambda -> "a lambda requires an expected function type"
  | Not_a_function -> "expected a function"
  | Visibility_mismatch -> "explicit and implicit arguments do not match"
  | Type_mismatch -> "type mismatch"
  | Invalid_universe -> "universe level is outside the supported range"
