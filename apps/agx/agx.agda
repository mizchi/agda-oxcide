{-# OPTIONS --safe --without-K #-}
module agx where
open import Agda.Builtin.Nat using (Nat)
open import Agda.Builtin.Equality using (_≡_; refl)
data Outcome : Set where success rejected usage resource io internal : Outcome
exit-status : Outcome → Nat
exit-status success = 0
exit-status rejected = 1
exit-status usage = 2
exit-status resource = 3
exit-status io = 4
exit-status internal = 70
resource-status : exit-status resource ≡ 3
resource-status = refl
rejection-status : exit-status rejected ≡ 1
rejection-status = refl
