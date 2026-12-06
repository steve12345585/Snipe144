// Copyright 2026 The SnipeBrowser Authors
// Use of this source code is governed by a BSD-style license.

#ifndef NET_DHT_BEP44_VERIFY_H_
#define NET_DHT_BEP44_VERIFY_H_

#include <string>

#include "net/dht/mainline_client.h"

namespace net::dht {

// Verify a BEP 44 mutable item's ed25519 signature.
//
// Per BEP 44, the signed payload is the canonical concatenation:
//   (optional) "4:salt" + <len> ":" + salt
//   then       "3:seqi" + <seq> + "e1:v" + <len> ":" + <value bytes>
// signed with the item's ed25519 public key k.
//
// Returns true only if the signature verifies exactly.
bool VerifyBep44Signature(const Bep44Item& item);

// SNS binding validation on top of raw signature verification:
// checks signature, expiry (e > now), and extracts the owner public key.
// |binding_v| is the canonical-JSON value of the binding item.
// Returns owner_pk hex (64 chars) on success, empty on any failure.
std::string ValidateBindingAndExtractOwner(const Bep44Item& item,
                                           int64_t now_unix);

}  // namespace net::dht

#endif  // NET_DHT_BEP44_VERIFY_H_
