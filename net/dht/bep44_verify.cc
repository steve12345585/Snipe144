// Copyright 2026 The SnipeBrowser Authors
// Use of this source code is governed by a BSD-style license.

#include "net/dht/bep44_verify.h"

#include "base/strings/string_number_conversions.h"
#include "third_party/boringssl/src/include/openssl/curve25519.h"

namespace net::dht {

namespace {

// Build the exact byte string a BEP 44 signature covers.
std::string SignedPayload(const Bep44Item& item) {
  std::string out;
  if (!item.salt.empty()) {
    out += "4:salt";
    out += std::to_string(item.salt.size());
    out += ":";
    out += item.salt;
  }
  out += "3:seqi";
  out += std::to_string(item.seq);
  out += "e1:v";
  out += std::to_string(item.v.size());
  out += ":";
  out += item.v;
  return out;
}

// Minimal canonical-JSON string extraction for flat {"k":"v"} or {"k":int}
// objects — the binding payload is small and schema-fixed, so a full JSON
// parser is unnecessary here. Returns empty on absent/malformed.
std::string JsonGetString(const std::string& json, const std::string& key) {
  std::string needle = "\"" + key + "\":\"";
  size_t pos = json.find(needle);
  if (pos == std::string::npos)
    return "";
  pos += needle.size();
  size_t end = json.find('"', pos);
  if (end == std::string::npos)
    return "";
  return json.substr(pos, end - pos);
}

int64_t JsonGetInt(const std::string& json, const std::string& key) {
  std::string needle = "\"" + key + "\":";
  size_t pos = json.find(needle);
  if (pos == std::string::npos)
    return -1;
  pos += needle.size();
  int64_t value = 0;
  bool any = false;
  while (pos < json.size() && json[pos] >= '0' && json[pos] <= '9') {
    value = value * 10 + (json[pos] - '0');
    any = true;
    pos++;
  }
  return any ? value : -1;
}

}  // namespace

bool VerifyBep44Signature(const Bep44Item& item) {
  if (item.k.size() != 32 || item.sig.size() != 64)
    return false;
  std::string payload = SignedPayload(item);
  return ED25519_verify(
             reinterpret_cast<const uint8_t*>(payload.data()), payload.size(),
             reinterpret_cast<const uint8_t*>(item.sig.data()),
             reinterpret_cast<const uint8_t*>(item.k.data())) == 1;
}

std::string ValidateBindingAndExtractOwner(const Bep44Item& item,
                                           int64_t now_unix) {
  if (!VerifyBep44Signature(item))
    return "";
  std::string owner = JsonGetString(item.v, "o");
  int64_t expiry = JsonGetInt(item.v, "e");
  if (expiry <= 0 || expiry <= now_unix)
    return "";
  if (owner.size() != 64)
    return "";
  // Must be lowercase hex.
  for (char c : owner) {
    bool hex = (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f');
    if (!hex)
      return "";
  }
  return owner;
}

}  // namespace net::dht
