{-# OPTIONS --safe --without-K #-}

module tree where

open import Agda.Builtin.Nat using (Nat; zero; suc; _+_)
open import Agda.Builtin.Bool using (Bool; true; false)
open import Agda.Builtin.List using (List; []; _∷_)
open import Agda.Builtin.Equality using (_≡_; refl)
open import Agda.Builtin.Maybe using (Maybe; just; nothing)

infixr 5 _++_

_++_ : {A : Set} → List A → List A → List A
[] ++ ys = ys
(x ∷ xs) ++ ys = x ∷ (xs ++ ys)

size : {A : Set} → List A → Nat
size [] = zero
size (_ ∷ xs) = suc (size xs)

append-size : {A : Set} (xs ys : List A) → size (xs ++ ys) ≡ size xs + size ys
append-size [] ys = refl
append-size (x ∷ xs) ys rewrite append-size xs ys = refl

-- Array children are represented by a binary concatenation spine. Token
-- payloads are byte sequences; non-empty tokens make byte ownership meaningful.
data Tree : Set where
  empty : Tree
  token : Nat → List Nat → Tree
  branch : Tree → Tree → Tree

text : Tree → List Nat
text empty = []
text (token byte rest) = byte ∷ rest
text (branch left right) = text left ++ text right

width : Tree → Nat
width empty = zero
width (token byte rest) = suc (size rest)
width (branch left right) = width left + width right

-- Cached widths agree with the exact, lossless reconstruction.
width-correct : (tree : Tree) → size (text tree) ≡ width tree
width-correct empty = refl
width-correct (token byte rest) = refl
width-correct (branch left right)
  rewrite append-size (text left) (text right)
        | width-correct left | width-correct right = refl

-- The right sibling's red offset starts exactly after the left sibling.
right-offset : Nat → Tree → Nat
right-offset start left = start + width left

right-offset-correct : (start : Nat) (left : Tree) →
  right-offset start left ≡ start + size (text left)
right-offset-correct start left rewrite width-correct left = refl

-- A successful programmable search carries evidence that its predicate holds.
record Hit (predicate : Tree → Bool) : Set where
  constructor hit
  field
    found : Tree
    matches : predicate found ≡ true

first : (predicate : Tree → Bool) → List Tree → Maybe (Hit predicate)
first predicate [] = nothing
first predicate (tree ∷ rest) with predicate tree in evidence
... | true = just (hit tree evidence)
... | false = first predicate rest

preorder : Tree → List Tree
preorder empty = empty ∷ []
preorder tree@(token _ _) = tree ∷ []
preorder tree@(branch left right) = tree ∷ (preorder left ++ preorder right)

query : (predicate : Tree → Bool) → Tree → Maybe (Hit predicate)
query predicate tree = first predicate (preorder tree)

-- Structural nesting preserves source bytes; empty recovery nodes add no text.
append-empty : {A : Set} (xs : List A) → xs ++ [] ≡ xs
append-empty [] = refl
append-empty (x ∷ xs) rewrite append-empty xs = refl

recovery-preserves-text : (tree : Tree) → text (branch tree empty) ≡ text tree
recovery-preserves-text tree = append-empty (text tree)
