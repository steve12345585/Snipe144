// Copyright 2026 The SnipeBrowser Authors
// Use of this source code is governed by a BSD-style license.

#include "net/dht/mainline_client.h"

#include <algorithm>
#include <cstdio>
#include <cstdlib>

#include "base/functional/bind.h"
#include "base/rand_util.h"
#include "base/time/time.h"
#include "base/timer/timer.h"
#include "third_party/boringssl/src/include/openssl/sha.h"
#include "net/base/io_buffer.h"
#include "net/base/ip_address.h"
#include "net/base/net_errors.h"
#include "net/socket/udp_server_socket.h"

namespace net::dht {

namespace {

constexpr size_t kAlpha = 3;              // Kademlia concurrency
constexpr size_t kK = 8;                  // closest-set size to settle on
constexpr base::TimeDelta kQueryTimeout = base::Seconds(5);
constexpr base::TimeDelta kLookupDeadline = base::Seconds(30);
constexpr size_t kMaxDatagram = 65536;

NodeId RandomNodeId() {
  NodeId id;
  base::RandBytes(id);
  return id;
}

// Compact node info: 20 bytes id + 4 bytes IPv4 + 2 bytes port (big-endian).
std::vector<DhtNode> ParseCompactNodes(const std::string& packed) {
  std::vector<DhtNode> out;
  for (size_t off = 0; off + 26 <= packed.size(); off += 26) {
    DhtNode node;
    memcpy(node.id.data(), packed.data() + off, 20);
    const uint8_t* ip = reinterpret_cast<const uint8_t*>(packed.data() + off + 20);
    char buf[16];
    snprintf(buf, sizeof(buf), "%u.%u.%u.%u", ip[0], ip[1], ip[2], ip[3]);
    node.ip = buf;
    node.port = (static_cast<uint16_t>(ip[4]) << 8) | ip[5];
    if (node.port != 0)
      out.push_back(node);
  }
  return out;
}

}  // namespace

int CompareDistance(const NodeId& a, const NodeId& b, const NodeId& target) {
  for (size_t i = 0; i < 20; i++) {
    uint8_t da = a[i] ^ target[i];
    uint8_t db = b[i] ^ target[i];
    if (da != db)
      return da < db ? -1 : 1;
  }
  return 0;
}

NodeId Bep44Target(const std::string& k, const std::string& salt) {
  std::string input = k + salt;
  NodeId out;
  SHA1(reinterpret_cast<const uint8_t*>(input.data()), input.size(), out.data());
  return out;
}

struct MainlineClient::Impl {
  explicit Impl(std::vector<std::string> bootstrap) {
    for (const auto& entry : bootstrap) {
      size_t colon = entry.rfind(':');
      if (colon == std::string::npos)
        continue;
      DhtNode node;
      node.ip = entry.substr(0, colon);
      node.port = static_cast<uint16_t>(atoi(entry.c_str() + colon + 1));
      // Bootstrap ids unknown — zero id; replaced with real ids on contact.
      node.id.fill(0);
      bootstrap_nodes.push_back(node);
    }
  }

  struct PendingQuery {
    std::string tid;
    DhtNode node;
    base::TimeTicks sent_at;
  };

  struct LookupState {
    NodeId target;
    LookupCallback callback;
    std::vector<DhtNode> candidates;   // sorted ascending by distance to target
    std::map<std::string, bool> queried;  // "ip:port" -> true
    std::map<std::string, PendingQuery> outstanding;  // tid -> query
    std::optional<Bep44Item> item;
    bool finished = false;
    base::TimeTicks start_time;
  };

  bool started = false;
  std::unique_ptr<UDPServerSocket> socket;
  NodeId our_id = RandomNodeId();
  std::vector<DhtNode> bootstrap_nodes;
  std::vector<std::unique_ptr<LookupState>> lookups;
  uint16_t next_tid = 1;
  bool read_in_progress = false;
  scoped_refptr<IOBufferWithSize> read_buf;
  IPEndPoint read_from;
  base::RetainingOneShotTimer sweep_timer;

  void EnsureSweepTimer() {
    if (!sweep_timer.IsRunning()) {
      sweep_timer.Start(FROM_HERE, base::Seconds(1),
                        base::BindRepeating(
                            [](MainlineClient::Impl* self) {
                              for (const auto& s : self->lookups)
                                if (!s->finished)
                                  self->PumpQueries(s.get());
                              self->RetireFinished();
                            },
                            this));
    }
  }

  // ---- socket lifecycle ----

  void Start(base::OnceClosure done) {
    socket = std::make_unique<UDPServerSocket>(nullptr, net::NetLogSource());
    IPEndPoint bind_addr(IPAddress::IPv4AllZeros(), 0);
    int rv = socket->Listen(bind_addr);
    if (rv != OK) {
      socket.reset();
    } else {
      started = true;
    }
    std::move(done).Run();
  }


  // ---- lookup machinery ----

  void Lookup(const NodeId& target, LookupCallback callback) {
    auto state = std::make_unique<LookupState>();
    state->target = target;
    state->callback = std::move(callback);
    state->start_time = base::TimeTicks::Now();
    for (const auto& bn : bootstrap_nodes)
      AddCandidate(state.get(), bn);
    LookupState* raw = state.get();
    lookups.push_back(std::move(state));
    PumpQueries(raw);
    EnsureSweepTimer();
    PumpReads();
  }

  static bool LessByDistance(const DhtNode& a, const DhtNode& b, const NodeId& t) {
    return CompareDistance(a.id, b.id, t) < 0;
  }

  void AddCandidate(LookupState* state, const DhtNode& node) {
    std::string key = node.ip + ":" + std::to_string(node.port);
    if (state->queried.count(key))
      return;
    for (const auto& c : state->candidates) {
      if (c.ip == node.ip && c.port == node.port)
        return;
    }
    state->candidates.push_back(node);
    std::sort(state->candidates.begin(), state->candidates.end(),
              [&](const DhtNode& a, const DhtNode& b) {
                return LessByDistance(a, b, state->target);
              });
    if (state->candidates.size() > 64)
      state->candidates.resize(64);
  }

  void PumpQueries(LookupState* state) {
    if (state->finished)
      return;
    // Deadline check.
    if (base::TimeTicks::Now() - state->start_time > kLookupDeadline) {
      Finish(state, true, false);
      return;
    }
    // Sweep timed-out queries.
    base::TimeTicks now = base::TimeTicks::Now();
    for (auto it = state->outstanding.begin(); it != state->outstanding.end();) {
      if (now - it->second.sent_at > kQueryTimeout)
        it = state->outstanding.erase(it);
      else
        ++it;
    }
    // Launch new queries up to alpha.
    while (state->outstanding.size() < kAlpha) {
      DhtNode next;
      bool found = false;
      for (const auto& c : state->candidates) {
        std::string key = c.ip + ":" + std::to_string(c.port);
        if (!state->queried.count(key)) {
          next = c;
          found = true;
          break;
        }
      }
      if (!found)
        break;
      SendGet(state, next);
    }
    // Completion: nothing outstanding and nothing left to query.
    if (state->outstanding.empty()) {
      bool any_left = false;
      size_t settled = 0;
      for (const auto& c : state->candidates) {
        std::string key = c.ip + ":" + std::to_string(c.port);
        if (!state->queried.count(key)) {
          any_left = true;
          break;
        }
        if (++settled >= kK)
          break;
      }
      if (!any_left)
        Finish(state, true, false);
    }
  }

  void SendGet(LookupState* state, const DhtNode& node) {
    std::string tid;
    tid.push_back(static_cast<char>(next_tid >> 8));
    tid.push_back(static_cast<char>(next_tid & 0xff));
    next_tid++;

    BencodeValue args = BencodeValue::Dict();
    args.dict["id"] = BencodeValue::String(
        std::string(reinterpret_cast<const char*>(our_id.data()), 20));
    args.dict["target"] = BencodeValue::String(
        std::string(reinterpret_cast<const char*>(state->target.data()), 20));

    BencodeValue msg = BencodeValue::Dict();
    msg.dict["t"] = BencodeValue::String(tid);
    msg.dict["y"] = BencodeValue::String("q");
    msg.dict["q"] = BencodeValue::String("get");
    msg.dict["a"] = args;

    std::string wire = BencodeEncode(msg);
    auto buf = base::MakeRefCounted<StringIOBuffer>(wire);

    IPAddress ip;
    if (!ip.AssignFromIPLiteral(node.ip))
      return;
    IPEndPoint dest(ip, node.port);

    std::string key = node.ip + ":" + std::to_string(node.port);
    state->queried[key] = true;

    PendingQuery pq;
    pq.tid = tid;
    pq.node = node;
    pq.sent_at = base::TimeTicks::Now();
    state->outstanding[tid] = pq;

    int rv = socket->SendTo(buf.get(), buf->size(), dest,
                            base::BindOnce([](int) {}));
    if (rv < 0 && rv != ERR_IO_PENDING) {
      state->outstanding.erase(tid);
    }
  }

  void PumpReads() {
    if (!started || read_in_progress)
      return;
    read_in_progress = true;
    read_buf = base::MakeRefCounted<IOBufferWithSize>(kMaxDatagram);
    DoRead();
  }

  void DoRead() {
    while (started) {
      int rv = socket->RecvFrom(
          read_buf.get(), kMaxDatagram, &read_from,
          base::BindOnce([](MainlineClient::Impl* self, int result) {
            self->read_in_progress = false;
            self->OnReadComplete(result);
          }, this));
      if (rv == ERR_IO_PENDING)
        return;
      if (rv > 0) {
        OnDatagram(reinterpret_cast<const uint8_t*>(read_buf->data()), rv);
        continue;  // drain synchronously while datagrams are ready
      }
      // rv <= 0 and not pending: transient error — re-arm via callback path.
      read_in_progress = false;
      return;
    }
  }

  void OnReadComplete(int result) {
    if (result > 0)
      OnDatagram(reinterpret_cast<const uint8_t*>(read_buf->data()), result);
    read_in_progress = false;
    PumpReads();
  }

  void OnDatagram(const uint8_t* data, size_t len) {
    auto parsed = BencodeDecode(
        std::string_view(reinterpret_cast<const char*>(data), len));
    if (!parsed || parsed->type != BencodeValue::Type::DICT)
      return;
    const BencodeValue* t = parsed->Find("t");
    const BencodeValue* y = parsed->Find("y");
    const BencodeValue* r = parsed->Find("r");
    if (!t || t->type != BencodeValue::Type::STRING || !y || !r ||
        y->str != "r" || r->type != BencodeValue::Type::DICT)
      return;

    // Find the lookup owning this transaction id.
    for (const auto& state_ptr : lookups) {
      LookupState* state = state_ptr.get();
      auto qit = state->outstanding.find(t->str);
      if (qit == state->outstanding.end())
        continue;
      DhtNode responder = qit->second.node;
      state->outstanding.erase(qit);

      // Adopt the responder's real node id as a candidate.
      const BencodeValue* id = r->Find("id");
      if (id && id->type == BencodeValue::Type::STRING && id->str.size() == 20) {
        DhtNode real;
        memcpy(real.id.data(), id->str.data(), 20);
        real.ip = responder.ip;
        real.port = responder.port;
        AddCandidate(state, real);
      }

      // Harvest closer nodes.
      const BencodeValue* nodes = r->Find("nodes");
      if (nodes && nodes->type == BencodeValue::Type::STRING) {
        for (const auto& n : ParseCompactNodes(nodes->str))
          AddCandidate(state, n);
      }

      // BEP 44 item present?
      const BencodeValue* v = r->Find("v");
      const BencodeValue* sig = r->Find("sig");
      const BencodeValue* k = r->Find("k");
      const BencodeValue* seq = r->Find("seq");
      if (v && sig && k && seq && v->type == BencodeValue::Type::STRING &&
          sig->type == BencodeValue::Type::STRING &&
          k->type == BencodeValue::Type::STRING &&
          seq->type == BencodeValue::Type::INTEGER && !state->item) {
        Bep44Item item;
        item.v = v->str;
        item.sig = sig->str;
        item.k = k->str;
        item.seq = seq->integer;
        const BencodeValue* salt = r->Find("salt");
        if (salt && salt->type == BencodeValue::Type::STRING)
          item.salt = salt->str;
        state->item = item;
        Finish(state, false, false);
        return;
      }

      PumpQueries(state);
      return;
    }
  }

  void Finish(LookupState* state, bool timed_out, bool network_error) {
    if (state->finished)
      return;
    state->finished = true;
    LookupResult result;
    result.item = state->item;
    result.timed_out = timed_out;
    result.network_error = network_error;
    for (size_t i = 0; i < state->candidates.size() && i < kK; i++)
      result.closest_nodes.push_back(state->candidates[i]);
    std::move(state->callback).Run(std::move(result));
  }

  void RetireFinished() {
    lookups.erase(
        std::remove_if(lookups.begin(), lookups.end(),
                       [](const std::unique_ptr<LookupState>& s) {
                         return s->finished;
                       }),
        lookups.end());
  }
};

MainlineClient::MainlineClient(std::vector<std::string> bootstrap_nodes)
    : impl_(std::make_unique<Impl>(std::move(bootstrap_nodes))) {}

MainlineClient::~MainlineClient() = default;

void MainlineClient::Start(base::OnceClosure done) {
  impl_->Start(std::move(done));
}

void MainlineClient::Lookup(const NodeId& target, LookupCallback callback) {
  if (!impl_->started) {
    LookupResult result;
    result.network_error = true;
    std::move(callback).Run(std::move(result));
    return;
  }
  impl_->Lookup(target, std::move(callback));
}

}  // namespace net::dht
