{-# OPTIONS --safe --without-K #-}
module lsp where
open import Agda.Builtin.Nat using (Nat)
open import Agda.Builtin.Bool using (Bool; true; false)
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

data Version : Set where initial updated : Version
applicable : Version → Version → Bool
applicable initial initial = true
applicable updated updated = true
applicable initial updated = false
applicable updated initial = false
stale-edit-is-rejected : applicable initial updated ≡ false
stale-edit-is-rejected = refl
current-edit-is-applicable : applicable updated updated ≡ true
current-edit-is-applicable = refl
-- These lifecycle laws do not refine native protocol dispatch or query caching.
