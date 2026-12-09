{-# OPTIONS --safe --without-K #-}
module formatter where
open import Agda.Builtin.List using (List; []; _∷_)
open import Agda.Builtin.Nat using (Nat)
open import Agda.Builtin.Equality using (_≡_; refl)
data Token : Set where word literal comment : Nat → Token; space newline : Token
significant : List Token → List Token
significant [] = []
significant (space ∷ rest) = significant rest
significant (newline ∷ rest) = significant rest
significant (word value ∷ rest) = word value ∷ significant rest
significant (literal value ∷ rest) = literal value ∷ significant rest
significant (comment value ∷ rest) = comment value ∷ significant rest
trailing-space-insignificant : (rest : List Token) →
  significant (space ∷ newline ∷ rest) ≡ significant (newline ∷ rest)
trailing-space-insignificant rest = refl
