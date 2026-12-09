{-# OPTIONS --safe --without-K #-}
module json where
open import Agda.Builtin.Nat using (Nat; zero; suc)
open import Agda.Builtin.Equality using (_≡_; refl)

data Budget : Set where exhausted : Budget; available : Nat → Budget
spend : Budget → Budget
spend exhausted = exhausted
spend (available zero) = exhausted
spend (available (suc n)) = available n

exhaustion-is-stable : spend exhausted ≡ exhausted
exhaustion-is-stable = refl
spending-progress : (n : Nat) → spend (available (suc n)) ≡ available n
spending-progress n = refl
-- This model states the fuel convention. It does not establish a refinement
-- between the native codec and the complete RFC 8259 grammar.
