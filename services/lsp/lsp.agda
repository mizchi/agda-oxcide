{-# OPTIONS --safe --without-K #-}
module lsp where
open import Agda.Builtin.Nat using (Nat)
open import Agda.Builtin.Equality using (_≡_; refl)

data Phase : Set where created running shutdown : Phase
exit-code : Phase → Nat
exit-code shutdown = 0
exit-code created = 1
exit-code running = 1

graceful-exit : exit-code shutdown ≡ 0
graceful-exit = refl
premature-exit : exit-code running ≡ 1
premature-exit = refl
-- These lifecycle laws do not refine native protocol dispatch or query caching.
