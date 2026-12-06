// Copyright 2026 The SnipeBrowser Authors
// Use of this source code is governed by a BSD-style license.

#include "net/dht/bencode.h"

namespace net::dht {

BencodeValue BencodeValue::Integer(int64_t v) {
  BencodeValue out;
  out.type = Type::INTEGER;
  out.integer = v;
  return out;
}

BencodeValue BencodeValue::String(std::string v) {
  BencodeValue out;
  out.type = Type::STRING;
  out.str = std::move(v);
  return out;
}

BencodeValue BencodeValue::List() {
  BencodeValue out;
  out.type = Type::LIST;
  return out;
}

BencodeValue BencodeValue::Dict() {
  BencodeValue out;
  out.type = Type::DICT;
  return out;
}

const BencodeValue* BencodeValue::Find(std::string_view key) const {
  if (type != Type::DICT)
    return nullptr;
  auto it = dict.find(std::string(key));
  return it == dict.end() ? nullptr : &it->second;
}

const BencodeValue* BencodeValue::FindNested(std::string_view dot_path) const {
  const BencodeValue* cur = this;
  size_t pos = 0;
  while (cur) {
    size_t dot = dot_path.find('.', pos);
    std::string_view key = dot_path.substr(
        pos, dot == std::string_view::npos ? dot : dot - pos);
    cur = cur->Find(key);
    if (dot == std::string_view::npos)
      break;
    pos = dot + 1;
  }
  return cur;
}

namespace {

class Decoder {
 public:
  explicit Decoder(std::string_view input) : input_(input) {}

  std::optional<BencodeValue> Decode() {
    auto v = DecodeValue();
    if (!v || pos_ != input_.size())
      return std::nullopt;
    return v;
  }

 private:
  std::optional<BencodeValue> DecodeValue() {
    if (pos_ >= input_.size())
      return std::nullopt;
    char c = input_[pos_];
    if (c == 'i')
      return DecodeInteger();
    if (c == 'l')
      return DecodeList();
    if (c == 'd')
      return DecodeDict();
    if (c >= '0' && c <= '9')
      return DecodeString();
    return std::nullopt;
  }

  std::optional<BencodeValue> DecodeInteger() {
    pos_++;  // consume 'i'
    size_t end = input_.find('e', pos_);
    if (end == std::string_view::npos || end == pos_)
      return std::nullopt;
    std::string_view digits = input_.substr(pos_, end - pos_);
    // No leading zeros, "-0" invalid.
    if (digits.size() > 1 && digits[0] == '0')
      return std::nullopt;
    if (digits == "-0")
      return std::nullopt;
    int64_t value = 0;
    bool neg = false;
    size_t i = 0;
    if (digits[0] == '-') {
      neg = true;
      i = 1;
      if (digits.size() == 1)
        return std::nullopt;
    }
    for (; i < digits.size(); i++) {
      if (digits[i] < '0' || digits[i] > '9')
        return std::nullopt;
      value = value * 10 + (digits[i] - '0');
      if (value < 0)  // overflow
        return std::nullopt;
    }
    pos_ = end + 1;
    return BencodeValue::Integer(neg ? -value : value);
  }

  std::optional<BencodeValue> DecodeString() {
    size_t colon = input_.find(':', pos_);
    if (colon == std::string_view::npos)
      return std::nullopt;
    size_t len = 0;
    for (size_t i = pos_; i < colon; i++) {
      char c = input_[i];
      if (c < '0' || c > '9')
        return std::nullopt;
      len = len * 10 + (c - '0');
      if (len > input_.size())  // impossible length, bail early
        return std::nullopt;
    }
    if (colon + 1 + len > input_.size())
      return std::nullopt;
    BencodeValue v = BencodeValue::String(
        std::string(input_.substr(colon + 1, len)));
    pos_ = colon + 1 + len;
    return v;
  }

  std::optional<BencodeValue> DecodeList() {
    pos_++;  // consume 'l'
    BencodeValue out = BencodeValue::List();
    while (pos_ < input_.size() && input_[pos_] != 'e') {
      auto item = DecodeValue();
      if (!item)
        return std::nullopt;
      out.list.push_back(std::move(*item));
    }
    if (pos_ >= input_.size())
      return std::nullopt;
    pos_++;  // consume 'e'
    return out;
  }

  std::optional<BencodeValue> DecodeDict() {
    pos_++;  // consume 'd'
    BencodeValue out = BencodeValue::Dict();
    while (pos_ < input_.size() && input_[pos_] != 'e') {
      auto key = DecodeString();
      if (!key)
        return std::nullopt;
      auto val = DecodeValue();
      if (!val)
        return std::nullopt;
      out.dict[key->str] = std::move(*val);
    }
    if (pos_ >= input_.size())
      return std::nullopt;
    pos_++;  // consume 'e'
    return out;
  }

  std::string_view input_;
  size_t pos_ = 0;
};

void EncodeInto(const BencodeValue& v, std::string* out) {
  switch (v.type) {
    case BencodeValue::Type::INTEGER:
      out->push_back('i');
      out->append(std::to_string(v.integer));
      out->push_back('e');
      break;
    case BencodeValue::Type::STRING:
      out->append(std::to_string(v.str.size()));
      out->push_back(':');
      out->append(v.str);
      break;
    case BencodeValue::Type::LIST:
      out->push_back('l');
      for (const auto& item : v.list)
        EncodeInto(item, out);
      out->push_back('e');
      break;
    case BencodeValue::Type::DICT:
      out->push_back('d');
      for (const auto& [key, val] : v.dict) {
        out->append(std::to_string(key.size()));
        out->push_back(':');
        out->append(key);
        EncodeInto(val, out);
      }
      out->push_back('e');
      break;
  }
}

}  // namespace

std::optional<BencodeValue> BencodeDecode(std::string_view input) {
  if (input.empty() || input.size() > 2 * 1024 * 1024)  // DHT messages are small
    return std::nullopt;
  return Decoder(input).Decode();
}

std::string BencodeEncode(const BencodeValue& value) {
  std::string out;
  EncodeInto(value, &out);
  return out;
}

}  // namespace net::dht
