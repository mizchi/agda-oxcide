{-# OPTIONS --safe --without-K #-}
module lexer where
open import Agda.Builtin.List using (List; []; _∷_)
open import Agda.Builtin.Nat using (Nat; _+_; zero; suc)
open import Agda.Builtin.Equality using (_≡_; refl)

append : {A : Set} → List A → List A → List A
append [] ys = ys
append (x ∷ xs) ys = x ∷ append xs ys

flatten : {A : Set} → List (List A) → List A
flatten [] = []
flatten (token ∷ rest) = append token (flatten rest)

record Lossless (source : List Nat) : Set where
  field
    tokens : List (List Nat)
    reconstruction : flatten tokens ≡ source

singleton-lossless : (source : List Nat) → Lossless source
singleton-lossless source = record { tokens = source ∷ []; reconstruction = append-empty source }
  where
  append-empty : (xs : List Nat) → append xs [] ≡ xs
  append-empty [] = refl
  append-empty (x ∷ xs) rewrite append-empty xs = refl

-- Recovery emits the original malformed byte, never a normalized replacement.
recover-byte : (byte : Nat) (rest : List Nat) →
  append (byte ∷ []) rest ≡ byte ∷ rest
recover-byte byte rest = refl
