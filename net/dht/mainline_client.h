// Copyright 2026 The SnipeBrowser Authors
// Use of this source code is governed by a BSD-style license.

#ifndef NET_DHT_MAINLINE_CLIENT_H_
#define NET_DHT_MAINLINE_CLIENT_H_

#include <array>
#include <cstdint>
#include <map>
#include <memory>
#include <optional>
#include <string>
#include <vector>

#include "base/functional/callback.h"
#include "net/dht/bencode.h"

namespace net {

class UDPClientSocket;

namespace dht {

// A read-only Mainline DHT (BEP 5 / BEP 44) client.
//
// Performs iterative Kademlia lookups over UDP: given a 20-byte target,
// walks toward it through the network and either returns the BEP 44 item
// found there or the closest nodes seen. Read-only by design — never
// stores, never republishes, never answers queries.
//
// One instance is long-lived (holds the UDP socket); each lookup is an
// independent async operation.

using NodeId = std::array<uint8_t, 20>;

struct DhtNode {
  NodeId id;
  std::string ip;       // dotted-quad or v6 string, as decoded
  uint16_t port = 0;
};

// A BEP 44 mutable item as served by the DHT.
struct Bep44Item {
  std::string k;                     // ed25519 public key (32 bytes)
  std::string salt;                  // may be empty
  int64_t seq = 0;
  std::string sig;                   // ed25519 signature (64 bytes)
  std::string v;                     // value bytes (<= 1000 typically)
};

struct LookupResult {
  // Exactly one of these is meaningfully populated.
  std::optional<Bep44Item> item;          // target found and returned
  std::vector<DhtNode> closest_nodes;     // best nodes seen (for diagnostics/retry)

  bool timed_out = false;
  bool network_error = false;
};

class MainlineClient {
 public:
  // |bootstrap_nodes|: seed contacts — public mainline routers and the SNS
  // keeper cluster. ip:port strings.
  explicit MainlineClient(std::vector<std::string> bootstrap_nodes);
  ~MainlineClient();

  // Start an iterative lookup for |target|. Completion runs on the same
  // sequence. Only a bounded number of concurrent lookups are supported
  // internally; callers in practice serialize mesh resolutions.
  using LookupCallback = base::OnceCallback<void(LookupResult)>;
  void Lookup(const NodeId& target, LookupCallback callback);

  // Open the UDP socket. Must complete before lookups succeed.
  void Start(base::OnceClosure done);

 private:
  struct Impl;
  std::unique_ptr<Impl> impl_;
};

// XOR distance in the Kademlia sense, compared bytewise — smaller is closer.
// Returns -1/0/1 comparing distance(a,target) vs distance(b,target).
int CompareDistance(const NodeId& a, const NodeId& b, const NodeId& target);

// SHA1(k || salt) — the BEP 44 mutable-item target computation.
NodeId Bep44Target(const std::string& k, const std::string& salt);

}  // namespace dht
}  // namespace net

#endif  // NET_DHT_MAINLINE_CLIENT_H_
