{-# OPTIONS --safe --without-K #-}

module incremental where

open import Agda.Builtin.Nat using (Nat; zero; suc)
open import Agda.Builtin.List using (List; []; _∷_)
open import Agda.Builtin.Bool using (Bool; true; false)
open import Agda.Builtin.Equality using (_≡_; refl)
open import Agda.Builtin.Maybe using (Maybe; just; nothing)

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

-- A saturated membership memo may conservatively retain a duplicate dependency.
-- Repeating an unchanged dependency cannot turn validation into a change.
duplicate-unchanged-safe : {changes : List Bool} →
  AllUnchanged changes → any-changed (false ∷ changes) ≡ false
duplicate-unchanged-safe evidence = validated-reuse evidence

-- Model a path of query visits. A follow step stands for entering an unverified
-- derived query before visiting one dependency. Budget refusal cannot create a
-- value. This is not a refinement of callbacks, mutable state, or runtime stacks.
data Path : Set where
  value : Nat → Path
  follow : Path → Path

evaluate : Path → Nat
evaluate (value result) = result
evaluate (follow child) = evaluate child

bounded : Nat → Nat → Path → Maybe Nat
bounded zero depth path = nothing
bounded (suc steps) depth (value result) = just result
bounded (suc steps) zero (follow child) = nothing
bounded (suc steps) (suc depth) (follow child) = bounded steps depth child

bounded-success-preserves-value : (steps depth : Nat) (path : Path) (result : Nat) →
  bounded steps depth path ≡ just result → result ≡ evaluate path
bounded-success-preserves-value zero depth path result ()
bounded-success-preserves-value (suc steps) depth (value result) .result refl = refl
bounded-success-preserves-value (suc steps) zero (follow child) result ()
bounded-success-preserves-value (suc steps) (suc depth) (follow child) result evidence =
  bounded-success-preserves-value steps depth child result evidence

no-work-refuses : (depth : Nat) (path : Path) → bounded zero depth path ≡ nothing
no-work-refuses depth path = refl

no-depth-refuses-follow : (steps : Nat) (child : Path) →
  bounded steps zero (follow child) ≡ nothing
no-depth-refuses-follow zero child = refl
no-depth-refuses-follow (suc steps) child = refl
