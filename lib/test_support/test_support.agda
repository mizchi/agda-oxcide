{-# OPTIONS --safe --without-K #-}

module test_support where

open import Agda.Builtin.List using (List; []; _∷_)
open import Agda.Builtin.Equality using (_≡_; refl)

data Outcome : Set where
  passed assertion-failed infrastructure-failed : Outcome

aggregate : List Outcome → Outcome
aggregate [] = passed
aggregate (passed ∷ rest) = aggregate rest
aggregate (assertion-failed ∷ rest) = assertion-failed
aggregate (infrastructure-failed ∷ rest) = infrastructure-failed

append : List Outcome → List Outcome → List Outcome
append [] ys = ys
append (x ∷ xs) ys = x ∷ append xs ys

data Failed : Outcome → Set where
  assertion : Failed assertion-failed
  infrastructure : Failed infrastructure-failed

-- A failed case is never converted into a successful suite.
failure-preserved : (prefix suffix : List Outcome) {failure : Outcome} →
  Failed failure → Failed (aggregate (append prefix (failure ∷ suffix)))
failure-preserved [] suffix assertion = assertion
failure-preserved [] suffix infrastructure = infrastructure
failure-preserved (passed ∷ prefix) suffix failure = failure-preserved prefix suffix failure
failure-preserved (assertion-failed ∷ prefix) suffix failure = assertion
failure-preserved (infrastructure-failed ∷ prefix) suffix failure = infrastructure
