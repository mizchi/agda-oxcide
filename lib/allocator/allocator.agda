{-# OPTIONS --safe --without-K #-}

module allocator where

open import Agda.Builtin.Nat using (Nat; zero; suc; _+_)
open import Agda.Builtin.Equality using (_≡_; refl)

infix 4 _≤_

data _≤_ : Nat → Nat → Set where
  zero≤ : {n : Nat} → zero ≤ n
  step≤ : {a b : Nat} → a ≤ b → suc a ≤ suc b

-- Allocation publishes a range only when its complete padded end fits.
record Allocation (capacity start size : Nat) : Set where
  constructor allocation
  field
    fits : start + size ≤ capacity

publish : {capacity start size : Nat} → start + size ≤ capacity → Allocation capacity start size
publish = allocation

-- A handle's generation must agree with its arena. Reset cannot revive a handle.
data Valid (generation : Nat) : Nat → Set where
  current : Valid generation generation

data Empty : Set where

not-successor : (n : Nat) → n ≡ suc n → Empty
not-successor zero ()
not-successor (suc n) equality = not-successor n (predecessor equality)
  where
  predecessor : {a b : Nat} → suc a ≡ suc b → a ≡ b
  predecessor refl = refl

stale-after-reset : (generation : Nat) → Valid generation (suc generation) → Empty
stale-after-reset generation validity = not-successor generation (equal validity)
  where
  equal : {a b : Nat} → Valid a b → a ≡ b
  equal current = refl
