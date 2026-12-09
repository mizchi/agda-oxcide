{-# OPTIONS --safe --without-K #-}

module interner where

open import Agda.Builtin.Nat using (Nat; zero; suc; _+_)
open import Agda.Builtin.List using (List; []; _∷_)
open import Agda.Builtin.Bool using (Bool; true; false)
open import Agda.Builtin.Maybe using (Maybe; just; nothing)
open import Agda.Builtin.Equality using (_≡_; refl)

nat-equal : Nat → Nat → Bool
nat-equal zero zero = true
nat-equal zero (suc _) = false
nat-equal (suc _) zero = false
nat-equal (suc x) (suc y) = nat-equal x y

nat-reflexive : (n : Nat) → nat-equal n n ≡ true
nat-reflexive zero = refl
nat-reflexive (suc n) = nat-reflexive n

bytes-equal : List Nat → List Nat → Bool
bytes-equal [] [] = true
bytes-equal [] (_ ∷ _) = false
bytes-equal (_ ∷ _) [] = false
bytes-equal (x ∷ xs) (y ∷ ys) with nat-equal x y
... | true = bytes-equal xs ys
... | false = false

bytes-reflexive : (bytes : List Nat) → bytes-equal bytes bytes ≡ true
bytes-reflexive [] = refl
bytes-reflexive (x ∷ xs) rewrite nat-reflexive x = bytes-reflexive xs

record Entry : Set where
  constructor entry
  field
    identity : Nat
    spelling : List Nat

lookup : List Nat → List Entry → Maybe Nat
lookup bytes [] = nothing
lookup bytes (entry identity spelling ∷ rest) with bytes-equal bytes spelling
... | true = just identity
... | false = lookup bytes rest

-- Misses add a new entry; hits retain the exact existing table and identity.
record Interned : Set where
  constructor interned
  field
    identity : Nat
    entries : List Entry

intern : Nat → List Nat → List Entry → Interned
intern fresh bytes entries with lookup bytes entries
... | just existing = interned existing entries
... | nothing = interned fresh (entry fresh bytes ∷ entries)

inserted-found : (fresh : Nat) (bytes : List Nat) (entries : List Entry) →
  lookup bytes (entry fresh bytes ∷ entries) ≡ just fresh
inserted-found fresh bytes entries rewrite bytes-reflexive bytes = refl

intern-found : (fresh : Nat) (bytes : List Nat) (entries : List Entry) →
  lookup bytes (Interned.entries (intern fresh bytes entries)) ≡
  just (Interned.identity (intern fresh bytes entries))
intern-found fresh bytes entries with lookup bytes entries in evidence
... | just existing = evidence
... | nothing = inserted-found fresh bytes entries

hit-preserves-table : (fresh existing : Nat) (bytes : List Nat) (entries : List Entry) →
  lookup bytes entries ≡ just existing → intern fresh bytes entries ≡ interned existing entries
hit-preserves-table fresh existing bytes entries evidence rewrite evidence = refl

-- Model a single immutable quota. The implementation applies independent quotas
-- to retained bytes, spelling length, and collision chains. Machine integers,
-- array resizing, and exception atomicity require executable conformance checks.
data _≤_ : Nat → Nat → Set where
  zero≤ : {n : Nat} → zero ≤ n
  suc≤ : {m n : Nat} → m ≤ n → suc m ≤ suc n

≤-reflexive : (n : Nat) → n ≤ n
≤-reflexive zero = zero≤
≤-reflexive (suc n) = suc≤ (≤-reflexive n)

≤-weaken : {m n : Nat} → m ≤ n → m ≤ suc n
≤-weaken zero≤ = zero≤
≤-weaken (suc≤ evidence) = suc≤ (≤-weaken evidence)

reserve : Nat → Nat → Maybe Nat
reserve remaining zero = just remaining
reserve zero (suc requested) = nothing
reserve (suc remaining) (suc requested) = reserve remaining requested

reservation-does-not-add-credit : (remaining requested left : Nat) →
  reserve remaining requested ≡ just left → left ≤ remaining
reservation-does-not-add-credit remaining zero .remaining refl = ≤-reflexive remaining
reservation-does-not-add-credit zero (suc requested) left ()
reservation-does-not-add-credit (suc remaining) (suc requested) left evidence =
  ≤-weaken (reservation-does-not-add-credit remaining requested left evidence)

reservation-conserves-credit : (remaining requested left : Nat) →
  reserve remaining requested ≡ just left → requested + left ≡ remaining
reservation-conserves-credit remaining zero .remaining refl = refl
reservation-conserves-credit zero (suc requested) left ()
reservation-conserves-credit (suc remaining) (suc requested) left evidence
  rewrite reservation-conserves-credit remaining requested left evidence = refl

charge : Nat → Nat → Nat
charge remaining requested with reserve remaining requested
... | just left = left
... | nothing = remaining

rejected-charge-preserves-credit : (remaining requested : Nat) →
  reserve remaining requested ≡ nothing → charge remaining requested ≡ remaining
rejected-charge-preserves-credit remaining requested evidence rewrite evidence = refl
