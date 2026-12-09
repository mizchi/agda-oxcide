{-# OPTIONS --safe --without-K #-}

module builder where

open import Agda.Builtin.List using (List; []; _∷_)
open import Agda.Builtin.Nat using (Nat; zero; suc; _+_)
open import Agda.Builtin.Equality using (_≡_; refl)

append : List Nat → List Nat → List Nat
append [] ys = ys
append (x ∷ xs) ys = x ∷ append xs ys

size : List Nat → Nat
size [] = zero
size (_ ∷ xs) = suc (size xs)

append-size : (xs ys : List Nat) → size (append xs ys) ≡ size xs + size ys
append-size [] ys = refl
append-size (x ∷ xs) ys rewrite append-size xs ys = refl

append-associative : (xs ys zs : List Nat) →
  append (append xs ys) zs ≡ append xs (append ys zs)
append-associative [] ys zs = refl
append-associative (x ∷ xs) ys zs rewrite append-associative xs ys zs = refl

-- Appending chunks preserves their contents and order independently of growth.
chunks : List (List Nat) → List Nat
chunks [] = []
chunks (part ∷ rest) = append part (chunks rest)

clear : List Nat → List Nat
clear previous = []

clear-size : (previous : List Nat) → size (clear previous) ≡ zero
clear-size previous = refl
