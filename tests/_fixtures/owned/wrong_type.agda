{-# OPTIONS --safe --without-K #-}

module wrong_type where

open import Agda.Builtin.Nat using (Nat)
open import Agda.Builtin.Bool using (true)

bad : Nat
bad = true
