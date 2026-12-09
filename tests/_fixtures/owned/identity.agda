{-# OPTIONS --safe --without-K #-}

module identity where

identity : {A : Set} → A → A
identity value = value

dependent-identity : (A : Set) → A → A
dependent-identity A value = value
