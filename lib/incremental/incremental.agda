{-# OPTIONS --safe --without-K #-}

module incremental where

open import Agda.Builtin.Nat using (Nat)
open import Agda.Builtin.List using (List; []; _∷_)
open import Agda.Builtin.Bool using (Bool; true; false)
open import Agda.Builtin.Equality using (_≡_; refl)

-- Dependency values, rather than revision numbers alone, determine semantics.
record Cached (evaluate : List Nat → Nat) : Set where
  constructor cached
  field
    inputs : List Nat
    result : Nat
    correct : result ≡ evaluate inputs

reuse : {evaluate : List Nat → Nat} (previous : Cached evaluate)
  (current : List Nat) → Cached.inputs previous ≡ current →
  Cached.result previous ≡ evaluate current
reuse previous current refl = Cached.correct previous

-- Equal intermediate results can retain their old change stamp. Every pure
-- consumer sees the same result, even when the producer was recomputed.
backdating : (consumer : Nat → Nat) {previous current : Nat} →
  previous ≡ current → consumer previous ≡ consumer current
backdating consumer refl = refl

data AllUnchanged : List Bool → Set where
  empty : AllUnchanged []
  unchanged : {rest : List Bool} → AllUnchanged rest → AllUnchanged (false ∷ rest)

any-changed : List Bool → Bool
any-changed [] = false
any-changed (true ∷ rest) = true
any-changed (false ∷ rest) = any-changed rest

validated-reuse : {changes : List Bool} → AllUnchanged changes → any-changed changes ≡ false
validated-reuse empty = refl
validated-reuse (unchanged rest) = validated-reuse rest
