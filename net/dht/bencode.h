// Copyright 2026 The SnipeBrowser Authors
// Use of this source code is governed by a BSD-style license.

#ifndef NET_DHT_BENCODE_H_
#define NET_DHT_BENCODE_H_

#include <cstdint>
#include <map>
#include <optional>
#include <string>
#include <vector>

namespace net::dht {

// A bencode value: integer, byte string, list, or dictionary.
// Dictionaries use byte-string keys, stored sorted (canonical form).
struct BencodeValue {
  enum class Type { INTEGER, STRING, LIST, DICT };

  Type type = Type::INTEGER;
  int64_t integer = 0;
  std::string str;  // byte string (not necessarily UTF-8)
  std::vector<BencodeValue> list;
  std::map<std::string, BencodeValue> dict;

  static BencodeValue Integer(int64_t v);
  static BencodeValue String(std::string v);
  static BencodeValue List();
  static BencodeValue Dict();

  const BencodeValue* Find(std::string_view key) const;  // dict lookup, nullptr if absent
  const BencodeValue* FindNested(std::string_view dot_path) const;  // "r.nodes"
};

// Decode a bencode buffer. Returns nullopt on malformed input.
// Trailing garbage after the first complete value is an error unless
// |allow_trailing| is set (used for stream framing if ever needed).
std::optional<BencodeValue> BencodeDecode(std::string_view input);

// Encode a value to canonical bencode (dict keys sorted — std::map guarantees).
std::string BencodeEncode(const BencodeValue& value);

}  // namespace net::dht

#endif  // NET_DHT_BENCODE_H_
