{-# OPTIONS --safe --without-K #-}
module prover where
open import Agda.Builtin.Equality using (_≡_; refl)
record Candidate (A : Set) : Set where
  constructor candidate
  field term : A

-- Publication requires a checked inhabitant, not an untyped search proposal.
publish : {A : Set} → Candidate A → A
publish checked = Candidate.term checked
identity-candidate : (A : Set) → Candidate (A → A)
identity-candidate A = candidate (λ value → value)
identity-behavior : (A : Set) (value : A) → publish (identity-candidate A) value ≡ value
identity-behavior A value = refl
