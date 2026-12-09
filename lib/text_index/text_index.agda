{-# OPTIONS --safe --without-K #-}
module text_index where
open import Agda.Builtin.Nat using (Nat; zero; suc)
open import Agda.Builtin.Equality using (_≡_; refl)
data Scalar : Set where basic supplementary malformed : Scalar
utf16-width : Scalar → Nat
utf16-width basic = 1
utf16-width supplementary = 2
utf16-width malformed = 1
supplementary-pair : utf16-width supplementary ≡ 2
supplementary-pair = refl
recovery-progress : utf16-width malformed ≡ 1
recovery-progress = refl
-- The model records unit conventions; native checkpoint/search refinement is
-- separate from these laws and exercised by executable boundary tests.
