{-# OPTIONS --safe --without-K #-}
module linter where
open import Agda.Builtin.Nat using (Nat; zero; suc)
open import Agda.Builtin.Bool using (Bool; true; false)
open import Agda.Builtin.Equality using (_≡_; refl)
clean : Nat → Bool
clean zero = true
clean (suc _) = false
-- Classification uses the total issue count, not the retained diagnostic count.
truncated-issues-stay-dirty : (issues : Nat) → clean (suc issues) ≡ false
truncated-issues-stay-dirty issues = refl
