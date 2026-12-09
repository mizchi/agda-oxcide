{-# OPTIONS --safe --without-K #-}

module performance where

open import Agda.Builtin.Equality using (_≡_; refl)
open import Agda.Builtin.List using (List; []; _∷_)
open import Agda.Builtin.Nat using (Nat; zero; suc; _+_; _*_)

infixr 5 _++_

_++_ : List Nat → List Nat → List Nat
[] ++ ys = ys
(x ∷ xs) ++ ys = x ∷ (xs ++ ys)

sum : List Nat → Nat
sum [] = 0
sum (x ∷ xs) = x + sum xs

assoc : (a b c : Nat) → (a + b) + c ≡ a + (b + c)
assoc zero b c = refl
assoc (suc a) b c rewrite assoc a b c = refl

sum-append : (xs ys : List Nat) → sum (xs ++ ys) ≡ sum xs + sum ys
sum-append [] ys = refl
sum-append (x ∷ xs) ys rewrite sum-append xs ys | assoc x (sum xs) (sum ys) = refl

repeat-with-tail : Nat → List Nat → List Nat → List Nat
repeat-with-tail zero cycle tail = tail
repeat-with-tail (suc n) cycle tail = cycle ++ repeat-with-tail n cycle tail

-- Model the expected checksum for complete input cycles followed by a prefix.
-- The native tool uses machine integers. This model has unbounded naturals.
checksum : (n : Nat) (cycle tail : List Nat) →
  sum (repeat-with-tail n cycle tail) ≡ n * sum cycle + sum tail
checksum zero cycle tail = refl
checksum (suc n) cycle tail
  rewrite sum-append cycle (repeat-with-tail n cycle tail)
        | checksum n cycle tail
        | assoc (sum cycle) (n * sum cycle) (sum tail) = refl
