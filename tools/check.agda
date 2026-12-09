{-# OPTIONS --safe --without-K #-}

module check where

open import Agda.Builtin.Bool using (Bool; true; false)
open import Agda.Builtin.List using (List; []; _∷_)
open import Agda.Builtin.Equality using (_≡_; refl)

data Result : Set where
  passed failed : Result

-- A development verification aggregate must fail closed. Process execution,
-- filesystem traversal, hashing, and executable refinement remain trusted here.
aggregate : List Result → Result
aggregate [] = passed
aggregate (failed ∷ rest) = failed
aggregate (passed ∷ rest) = aggregate rest

all-passed : (results : List Result) → aggregate (passed ∷ results) ≡ aggregate results
all-passed results = refl

append : List Result → List Result → List Result
append [] ys = ys
append (x ∷ xs) ys = x ∷ append xs ys

failure-dominates : (prefix suffix : List Result) →
  aggregate (append prefix (failed ∷ suffix)) ≡ failed
failure-dominates [] suffix = refl
failure-dominates (failed ∷ prefix) suffix = refl
failure-dominates (passed ∷ prefix) suffix = failure-dominates prefix suffix
