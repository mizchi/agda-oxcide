{-# OPTIONS --safe --without-K #-}
module kernel where
open import Agda.Builtin.Nat using (Nat; zero; suc)
open import Agda.Builtin.Equality using (_≡_; refl)

-- Dependent and implicit identity are executable correspondence examples for
-- the de Bruijn terms in the native suite, not a proof of checker refinement.
identity : (A : Set) → A → A
identity A value = value
identity-beta : (A : Set) (value : A) → identity A value ≡ value
identity-beta A value = refl

implicit-identity : {A : Set} → A → A
implicit-identity value = value
implicit-beta : {A : Set} (value : A) → implicit-identity value ≡ value
implicit-beta value = refl

data Empty : Set where
suc-injective : {m n : Nat} → suc m ≡ suc n → m ≡ n
suc-injective refl = refl

-- A universe level cannot be identified with its strict successor.
no-self-universe : (level : Nat) → level ≡ suc level → Empty
no-self-universe zero ()
no-self-universe (suc level) evidence = no-self-universe level (suc-injective evidence)
