# Kite AI Hackathon 2026 - Project Concept

## Hackathon Details
- Event: Kite AI Global Hackathon 2026 (Encode Club)
- Dates: March 27 - April 26, 2026 (4 weeks)
- Track: Agentic Trading and Portfolio Management
- Chain: Kite AI EVM Layer 1 (chainId: 2368, RPC: rpc-testnet.gokite.ai)
- Key tech: x402 protocol, native USDC, cryptographic agent identity

## Project: TrustTrade Protocol

### Core Idea
An on-chain trading attestation system where AI trading agents cryptographically prove their strategy provenance and execution integrity on Kite chain.

The fundamental problem: When an autonomous agent executes a trade, there is no verifiable proof that the agent:
1. Followed its stated strategy (no hallucination/drift)
2. Was authorized by the principal
3. Did not manipulate its own performance history

TrustTrade solves this by anchoring each trade decision to a cryptographic attestation using SWORN-style verification + ARBITER consensus oracle.

### Architecture
Components (all to be built from scratch March 27+):

1. TrustTrade Attestation Contract (Solidity, Kite chain)
   - Stores agent identity, strategy hash, and trade attestation records
   - ERC-8004 compatible agent identity interface
   - On-chain merkle proof of strategy execution history

2. TrustTrade Oracle (new Go service)
   - Receives trade decisions + context
   - Verifies: strategy alignment, parameter bounds, authorization
   - Issues HMAC-signed attestation receipt
   - Posts receipt hash to Kite chain

3. TrustTrade Agent (Python/TypeScript)
   - Demo trading agent that uses x402 payments
   - Fetches market data, generates trade decisions
   - Submits decisions to oracle before executing
   - Attests each trade on-chain

4. TrustTrade Dashboard (React/Next.js)
   - Shows agent performance with on-chain provenance
   - Each trade links to attestation receipt
   - Trust score visualization

### Why Kite Chain
- x402 compatibility: agents pay oracle fees in USDC natively
- Cryptographic identity: each agent has verifiable DID on-chain
- Fast settlement: trade attestations need low latency
- Agent-first design: built for this use case

### Revenue Model (for demo)
- Per-trade attestation: 0.001 USDC via x402
- Portfolio audit (monthly): 5 USDC
- Enterprise API (continuous): 20 USDC/mo

### Track Alignment
Agentic Trading + Portfolio Management:
- Autonomous agents managing assets on Kite chain
- x402 payments between agents (oracle fees)
- On-chain portfolio history with cryptographic provenance
- ERC-8004 agent identity for each trading bot

### Key Differentiators
1. Trust-first: not just performance, but verified strategy adherence
2. x402 native: all fees paid in USDC on Kite chain (not wrapped)
3. Oracle consensus: multi-oracle verification (inspired by ARBITER)
4. Audit trail: every trade decision is provable, not just the result

### Week-by-Week Plan
Week 1 (Mar 27 - Apr 2): Smart contract on Kite testnet, basic oracle
Week 2 (Apr 3 - Apr 9): Trading agent + x402 integration
Week 3 (Apr 10 - Apr 16): Dashboard + end-to-end demo
Week 4 (Apr 17 - Apr 26): Polish, testing, submission

### IMPORTANT CONSTRAINTS
- Zero code before March 27
- All code built within the 4-week window
- No reuse of SWORN/ARBITER code (new project from scratch)
- Can reference SWORN architecture as inspiration only

### Related: ERC-8004 Hackathon (Mar 30 - Apr 12)
Same project (TrustTrade) can potentially be submitted to the ERC-8004 hackathon at early.surge.xyz with adaptation for the trading track focus.
- Prize pool: 0K SURGE tokens
- Focus: AI agents with verifiable trust executing on-chain strategies
- This is a natural fit with the TrustTrade concept

### Status
PLANNING ONLY. Building starts March 27.
