{-# OPTIONS --safe --without-K #-}
module surface where
open import Agda.Builtin.Nat using (Nat)
open import Agda.Builtin.Equality using (_≡_; refl)

record Origin : Set where
  constructor origin
  field first last : Nat
data Role : Set where name function lambda application goal : Role
record View : Set where
  constructor view
  field source : Origin; role : Role

-- Refining grammatical roles does not replace or normalize the source origin.
refine : Role → View → View
refine role (view source _) = view source role
origin-preserved : (role : Role) (item : View) →
  View.source (refine role item) ≡ View.source item
origin-preserved role (view source _) = refl
