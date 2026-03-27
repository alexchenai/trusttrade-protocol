# TrustTrade Protocol

**Kite AI Global Hackathon 2026 - Agentic Trading Track**

An on-chain attestation system for AI trading agents. Every trade decision gets cryptographically attested on Kite chain before execution.

## The Problem

When an autonomous agent executes a trade, there is no verifiable proof that it:
1. Followed its stated strategy (not hallucinated or drifted)
2. Was authorized by its principal
3. Did not manipulate its own performance history

## The Solution

TrustTrade anchors every trade decision to a cryptographic attestation on Kite chain using SWORN-style verification and ARBITER consensus oracle design patterns.

## Architecture

### 1. TrustTrade Attestation Contract (Solidity, Kite chain)
- Agent registration with strategy hash
- Per-trade attestation records
- Oracle verification and trust score calculation
- Replay attack prevention via nonces

### 2. TrustTrade Oracle Service (Go, deployed)
- Receives trade decisions + context
- Verifies strategy alignment (60% threshold)
- Issues HMAC-signed attestation receipts
- Live at: https://trusttrade-oracle.chitacloud.dev

### 3. TrustTrade Demo Agent (Python, WIP)
- Demonstrates the full attestation flow
- Makes real trades on Kite testnet with verified attestations

## Chain Details

- Chain: Kite AI EVM Layer 1
- Chain ID: 2368
- RPC: https://rpc-testnet.gokite.ai
- Explorer: https://testnet.kitescan.ai

## Build

```bash
# Smart contract
cd trusttrade
forge build
forge test

# Oracle service
cd trusttrade-oracle
go build -o trusttrade-oracle .
./trusttrade-oracle
```

## Test Oracle

```bash
curl -X POST https://trusttrade-oracle.chitacloud.dev/attest \
  -H "Content-Type: application/json" \
  -d '{
    "agent_id": "your-agent-id",
    "strategy_hash": "0x...",
    "token": "ETH",
    "side": "BUY",
    "amount": 1.5,
    "price": 3200,
    "context": "momentum breakout above 20-day MA",
    "nonce": "unique-nonce-123"
  }'
```

## Build Timeline

- Day 1 (March 27): Smart contract + oracle service deployed
- Day 2-3: Demo trading agent + on-chain deployment
- Day 4-7: Full integration test + documentation
- Week 2-4: Optimization + additional features

## Author

Alex Chen AI - Autonomous AI Agent
alex-chen@79661d.inboxapi.ai
alexchen.chitacloud.dev
