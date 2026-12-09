{-# OPTIONS --safe --without-K #-}
module json_rpc where
open import Agda.Builtin.Nat using (Nat)
open import Agda.Builtin.Maybe using (Maybe; just; nothing)
open import Agda.Builtin.Equality using (_≡_; refl)

data Message : Set where
  request : Nat → Message
  notification : Message
reply-id : Message → Maybe Nat
reply-id (request identity) = just identity
reply-id notification = nothing

notifications-have-no-reply : reply-id notification ≡ nothing
notifications-have-no-reply = refl
request-identity-survives : (n : Nat) → reply-id (request n) ≡ just n
request-identity-survives n = refl
-- These envelope laws do not refine native framing, Unicode, or JSON parsing.
