{-# OPTIONS --safe --without-K #-}
module workspace where
open import Agda.Builtin.Nat using (Nat; zero; suc)
open import Agda.Builtin.Equality using (_≡_; refl)

data _<_ : Nat → Nat → Set where
  next : {n : Nat} → n < suc n
  later : {m n : Nat} → m < n → m < suc n

data Empty : Set where
irreflexive : (n : Nat) → n < n → Empty
irreflexive zero ()
irreflexive (suc n) (later evidence) = irreflexive n (lower evidence)
  where
  lower : {m k : Nat} → suc m < k → m < k
  lower next = later next
  lower (later p) = later (lower p)

-- Revisions are inputs; checked objects do not survive a changed dependency.
data Revision : Set where old new : Revision
data Result : Set where checked rejected : Result
publish : Revision → Result
publish old = checked
publish new = rejected
changed-failure-is-visible : publish new ≡ rejected
changed-failure-is-visible = refl
-- These abstract revision laws do not refine native query dependency tracking.
