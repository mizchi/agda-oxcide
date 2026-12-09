{-# OPTIONS --safe --without-K #-}

module source where

open import Agda.Builtin.Nat using (Nat; zero; suc; _+_)
open import Agda.Builtin.List using (List; []; _∷_)
open import Agda.Builtin.Equality using (_≡_; refl)

private
  variable
    A : Set

infixr 5 _++_

_++_ : List A → List A → List A
[] ++ ys = ys
(x ∷ xs) ++ ys = x ∷ (xs ++ ys)

take : Nat → List A → List A
take zero xs = []
take (suc n) [] = []
take (suc n) (x ∷ xs) = x ∷ take n xs

drop : Nat → List A → List A
drop zero xs = xs
drop (suc n) [] = []
drop (suc n) (x ∷ xs) = drop n xs

size : List A → Nat
size [] = zero
size (_ ∷ xs) = suc (size xs)

-- A snapshot's slices reconstruct every byte, including invalid UTF-8 bytes.
reconstruct : (n : Nat) (xs : List A) → take n xs ++ drop n xs ≡ xs
reconstruct zero xs = refl
reconstruct (suc n) [] = refl
reconstruct (suc n) (x ∷ xs) rewrite reconstruct n xs = refl

replace : Nat → Nat → List A → List A → List A
replace start removed inserted source =
  take start source ++ (inserted ++ drop removed (drop start source))

-- The model saturates out-of-range cuts. The implementation instead rejects
-- them; implementation correspondence is asserted only for validated ranges.
no-op : (start : Nat) (source : List A) → replace start zero [] source ≡ source
no-op start source = reconstruct start source

replace-all : (inserted source : List A) →
  replace zero (size source) inserted source ≡ inserted
replace-all = helper
  where
  drop-all : (xs : List A) → drop (size xs) xs ≡ []
  drop-all [] = refl
  drop-all (_ ∷ xs) = drop-all xs

  append-empty : (xs : List A) → xs ++ [] ≡ xs
  append-empty [] = refl
  append-empty (x ∷ xs) rewrite append-empty xs = refl

  helper : (inserted source : List A) →
    replace zero (size source) inserted source ≡ inserted
  helper inserted source rewrite drop-all source = append-empty inserted
