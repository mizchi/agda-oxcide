{-# OPTIONS --safe --without-K #-}
module utf8 where
open import Agda.Builtin.Nat using (Nat; zero; suc)
open import Agda.Builtin.Equality using (_≡_; refl)

data Width : Set where one two three four : Width
bytes : Width → Nat
bytes one = 1
bytes two = 2
bytes three = 3
bytes four = 4

data Positive : Nat → Set where positive : {n : Nat} → Positive (suc n)
progress : (width : Width) → Positive (bytes width)
progress one = positive
progress two = positive
progress three = positive
progress four = positive

-- The recovery model always consumes one byte, retaining every malformed byte.
recovery-width : Nat
recovery-width = 1
recovery-progress : Positive recovery-width
recovery-progress = positive
