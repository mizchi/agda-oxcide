{-# OPTIONS --safe --without-K #-}

module byte_scan where

open import Agda.Builtin.Nat using (Nat; zero; suc)
open import Agda.Builtin.List using (List; []; _∷_)
open import Agda.Builtin.Bool using (Bool; true; false)
open import Agda.Builtin.Maybe using (Maybe; just; nothing)
open import Agda.Builtin.Equality using (_≡_; refl)

equal : Nat → Nat → Bool
equal zero zero = true
equal zero (suc _) = false
equal (suc _) zero = false
equal (suc x) (suc y) = equal x y

reflexive : (n : Nat) → equal n n ≡ true
reflexive zero = refl
reflexive (suc n) = reflexive n

increment : Maybe Nat → Maybe Nat
increment nothing = nothing
increment (just n) = just (suc n)

find : Nat → List Nat → Maybe Nat
find needle [] = nothing
find needle (byte ∷ rest) with equal needle byte
... | true = just zero
... | false = increment (find needle rest)

head-found : (needle : Nat) (rest : List Nat) → find needle (needle ∷ rest) ≡ just zero
head-found needle rest rewrite reflexive needle = refl

data InBounds : Nat → List Nat → Set where
  here : {byte : Nat} {rest : List Nat} → InBounds zero (byte ∷ rest)
  there : {index byte : Nat} {rest : List Nat} → InBounds index rest → InBounds (suc index) (byte ∷ rest)

found-in-bounds : (needle : Nat) (bytes : List Nat) (index : Nat) →
  find needle bytes ≡ just index → InBounds index bytes
found-in-bounds needle [] index ()
found-in-bounds needle (byte ∷ rest) index evidence with equal needle byte
... | true with evidence
...   | refl = here
found-in-bounds needle (byte ∷ rest) index evidence | false with find needle rest in recursive
... | nothing = impossible evidence
  where
  impossible : {index : Nat} → nothing ≡ just index → InBounds index (byte ∷ rest)
  impossible ()
... | just previous with evidence
...   | refl = there (found-in-bounds needle rest previous recursive)
