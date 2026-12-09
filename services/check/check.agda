{-# OPTIONS --safe --without-K #-}
module check where
open import Agda.Builtin.Equality using (_≡_; refl)

data Outcome : Set where checked lexical syntax-failed typing resource : Outcome
data Accepted : Outcome → Set where success : Accepted checked
data Empty : Set where

resource-never-accepted : Accepted resource → Empty
resource-never-accepted ()
typing-never-accepted : Accepted typing → Empty
typing-never-accepted ()
lexical-never-accepted : Accepted lexical → Empty
lexical-never-accepted ()
