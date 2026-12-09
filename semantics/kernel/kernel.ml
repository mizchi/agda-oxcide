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
    invalid_arg "Kernel.create: negative resource limit";
  { remaining = max_steps; max_depth; max_globals; bindings = [||]; count = 0 }

let globals kernel = kernel.count
let remaining_steps kernel = kernel.remaining

let tick kernel depth =
  if depth > kernel.max_depth then raise (Resource_exhausted Depth);
  if kernel.remaining = 0 then raise (Resource_exhausted Steps);
  kernel.remaining <- kernel.remaining - 1

let rec lookup_at values remaining requested =
  match values with
  | value :: _ when remaining = 0 -> value
  | _ :: rest -> lookup_at rest (remaining - 1) requested
  | [] -> raise (Error (Unbound_variable requested))

let lookup values index =
  if index < 0 then raise (Error (Unbound_variable index));
  lookup_at values index index

let binding kernel index =
  if index < 0 || index >= kernel.count then
    raise (Error (Unknown_global index));
  match kernel.bindings.(index) with
  | Some binding -> binding
  | None -> assert false

let same_visibility expected actual =
  if expected <> actual then raise (Error Visibility_mismatch)

let universe = function
  | Universe level -> level
  | _ -> raise (Error Expected_type)

let rec evaluate kernel depth environment term =
  tick kernel depth;
  match term with
  | Var index -> lookup environment index
  | Global index -> (binding kernel index).value
  | Sort level -> Universe level
  | Pi (visibility, domain, body) ->
      Function
        ( visibility,
          evaluate kernel (depth + 1) environment domain,
          { environment; body } )
  | Lam (visibility, body) -> Abstraction (visibility, { environment; body })
  | App (visibility, fn, argument) ->
      let fn = evaluate kernel (depth + 1) environment fn in
      let argument = evaluate kernel (depth + 1) environment argument in
      apply kernel (depth + 1) visibility fn argument

and instantiate kernel depth closure argument =
  evaluate kernel depth (argument :: closure.environment) closure.body

and apply kernel depth visibility fn argument =
  tick kernel depth;
  match fn with
  | Abstraction (expected, closure) ->
      same_visibility expected visibility;
      instantiate kernel (depth + 1) closure argument
  | Neutral neutral -> Neutral (Apply (visibility, neutral, argument))
  | _ -> raise (Error Not_a_function)

let rec convertible kernel depth level left right =
  tick kernel depth;
  left == right
  ||
  match (left, right) with
  | Universe left, Universe right -> left = right
  | Function (lv, ld, lc), Function (rv, rd, rc) ->
      lv = rv
      && convertible kernel (depth + 1) level ld rd
      &&
      let fresh = Neutral (Local level) in
      convertible kernel (depth + 1) (level + 1)
        (instantiate kernel (depth + 1) lc fresh)
        (instantiate kernel (depth + 1) rc fresh)
  | Abstraction (lv, lc), Abstraction (rv, rc) ->
      lv = rv
      &&
      let fresh = Neutral (Local level) in
      convertible kernel (depth + 1) (level + 1)
        (instantiate kernel (depth + 1) lc fresh)
        (instantiate kernel (depth + 1) rc fresh)
  | Abstraction (visibility, closure), other ->
      let fresh = Neutral (Local level) in
      convertible kernel (depth + 1) (level + 1)
        (instantiate kernel (depth + 1) closure fresh)
        (apply kernel (depth + 1) visibility other fresh)
  | other, Abstraction (visibility, closure) ->
      let fresh = Neutral (Local level) in
      convertible kernel (depth + 1) (level + 1)
        (apply kernel (depth + 1) visibility other fresh)
        (instantiate kernel (depth + 1) closure fresh)
  | Neutral left, Neutral right ->
      neutral_equal kernel (depth + 1) level left right
  | _ -> false

and neutral_equal kernel depth level left right =
  tick kernel depth;
  match (left, right) with
  | Local left, Local right -> left = right
  | Apply (lv, lf, la), Apply (rv, rf, ra) ->
      lv = rv
      && neutral_equal kernel (depth + 1) level lf rf
      && convertible kernel (depth + 1) level la ra
  | _ -> false

let rec infer_value kernel depth types environment level term =
  tick kernel depth;
  match term with
  | Var index -> lookup types index
  | Global index -> (binding kernel index).type_
  | Sort universe ->
      if universe < 0 || universe >= 1024 then raise (Error Invalid_universe);
      Universe (universe + 1)
  | Pi (_, domain, codomain) ->
      let domain_level =
        universe (infer_value kernel (depth + 1) types environment level domain)
      in
      let domain_type = evaluate kernel (depth + 1) environment domain in
      let fresh = Neutral (Local level) in
      let codomain_level =
        universe
          (infer_value kernel (depth + 1) (domain_type :: types)
             (fresh :: environment) (level + 1) codomain)
      in
      Universe (max domain_level codomain_level)
  | Lam _ -> raise (Error Cannot_infer_lambda)
  | App (visibility, fn, argument) -> (
      match infer_value kernel (depth + 1) types environment level fn with
      | Function (expected, domain, codomain) ->
          same_visibility expected visibility;
          check_value kernel (depth + 1) types environment level argument domain;
          instantiate kernel (depth + 1) codomain
            (evaluate kernel (depth + 1) environment argument)
      | _ -> raise (Error Not_a_function))

and check_value kernel depth types environment level term expected =
  tick kernel depth;
  match (term, expected) with
  | Lam (visibility, body), Function (required, domain, codomain) ->
      same_visibility required visibility;
      let fresh = Neutral (Local level) in
      check_value kernel (depth + 1) (domain :: types) (fresh :: environment)
        (level + 1) body
        (instantiate kernel (depth + 1) codomain fresh)
  | _ ->
      let inferred =
        infer_value kernel (depth + 1) types environment level term
      in
      if not (convertible kernel (depth + 1) level inferred expected) then
        raise (Error Type_mismatch)

let rec quote kernel depth level value =
  tick kernel depth;
  match value with
  | Universe universe -> Sort universe
  | Function (visibility, domain, codomain) ->
      let fresh = Neutral (Local level) in
      Pi
        ( visibility,
          quote kernel (depth + 1) level domain,
          quote kernel (depth + 1) (level + 1)
            (instantiate kernel (depth + 1) codomain fresh) )
  | Abstraction (visibility, closure) ->
      Lam
        ( visibility,
          quote kernel (depth + 1) (level + 1)
            (instantiate kernel (depth + 1) closure (Neutral (Local level))) )
  | Neutral neutral -> quote_neutral kernel (depth + 1) level neutral

and quote_neutral kernel depth level = function
  | Local local ->
      if local < 0 || local >= level then raise (Error (Unbound_variable local));
      Var (level - local - 1)
  | Apply (visibility, fn, argument) ->
      tick kernel depth;
      App
        ( visibility,
          quote_neutral kernel (depth + 1) level fn,
          quote kernel (depth + 1) level argument )

let validated_type kernel type_ =
  ignore (universe (infer_value kernel 0 [] [] 0 type_));
  evaluate kernel 0 [] type_

type expected = {
  kernel : t;
  type_ : value;
  level : int;
  types : value list;
  environment : value list;
}

let prepare kernel type_ =
  {
    kernel;
    type_ = validated_type kernel type_;
    level = 0;
    types = [];
    environment = [];
  }

let locals expected = expected.level

let accepts expected term =
  try
    check_value expected.kernel 0 expected.types expected.environment
      expected.level term expected.type_;
    true
  with Error _ -> false

let visibility expected =
  match expected.type_ with
  | Function (visibility, _, _) -> Some visibility
  | _ -> None

let enter expected =
  tick expected.kernel expected.level;
  match expected.type_ with
  | Function (_, domain, codomain) ->
      let fresh = Neutral (Local expected.level) in
      {
        expected with
        level = expected.level + 1;
        types = domain :: expected.types;
        environment = fresh :: expected.environment;
        type_ = instantiate expected.kernel (expected.level + 1) codomain fresh;
      }
  | _ -> raise (Error Not_a_function)

let check kernel ~type_ term =
  check_value kernel 0 [] [] 0 term (validated_type kernel type_)

let infer kernel term = quote kernel 0 0 (infer_value kernel 0 [] [] 0 term)

let normalize kernel ~type_ term =
  check kernel ~type_ term;
  quote kernel 0 0 (evaluate kernel 0 [] term)

let define_prepared expected ~body =
  if expected.level <> 0 then
    invalid_arg "Kernel.define_prepared: expected a closed root type";
  let kernel = expected.kernel in
  if kernel.count = kernel.max_globals then raise (Resource_exhausted Globals);
  let type_ = expected.type_ in
  check_value kernel 0 [] [] 0 body type_;
  let value = evaluate kernel 0 [] body in
  if kernel.count = Array.length kernel.bindings then (
    let capacity = Array.length kernel.bindings in
    let added = min (max 8 capacity) (kernel.max_globals - capacity) in
    if added > Sys.max_array_length - capacity then
      raise (Resource_exhausted Globals);
    let bindings = Array.make (capacity + added) None in
    Array.blit kernel.bindings 0 bindings 0 capacity;
    kernel.bindings <- bindings);
  let id = kernel.count in
  kernel.bindings.(id) <- Some { type_; value; body };
  kernel.count <- id + 1;
  id

let define kernel ~type_ ~body = define_prepared (prepare kernel type_) ~body
let global_type kernel index = quote kernel 0 0 (binding kernel index).type_
let definition kernel index = (binding kernel index).body

let error_message = function
  | Unbound_variable _ -> "unbound de Bruijn variable"
  | Unknown_global _ -> "unknown or unchecked global"
  | Expected_type -> "expected a type"
  | Cannot_infer_lambda -> "a lambda requires an expected function type"
  | Not_a_function -> "expected a function"
  | Visibility_mismatch -> "explicit and implicit arguments do not match"
  | Type_mismatch -> "type mismatch"
  | Invalid_universe -> "universe level is outside the supported range"
