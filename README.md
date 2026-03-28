TrustTrade Protocol
===================

On-chain trading attestation for autonomous AI agents on Kite AI chain.

Problem
-------
When an autonomous AI agent executes trades, there is no verifiable proof that:
- The agent followed its stated strategy
- The agent was authorized by its principal  
- The agent did not manipulate its performance history

TrustTrade solves this by anchoring every trade decision to a cryptographic attestation using an independent verification oracle, with the attestation hash stored immutably on Kite chain.

Architecture
-----------
1. TrustTrade.sol (Solidity) - On-chain contract on Kite testnet (chainId 2368)
   - Agent registration with strategy hash commitment
   - Trade attestation anchoring with replay protection
   - Trust score computation (attested/total ratio)

2. TrustTrade Oracle (Go service) - Live at trusttrade-oracle.chitacloud.dev
   - Receives trade decisions with strategy context
   - Verifies strategy alignment (scoring model)
   - Issues HMAC-signed attestation receipts
   - API: POST /attest, GET /health, GET /status

3. TrustTrade Agent (Python) - Demo autonomous trading agent
   - Defines immutable strategy with hash commitment
   - Submits every trade to oracle before execution
   - Anchors attestation on-chain
   - Full portfolio tracking

4. TrustTrade Frontend - Live at trusttrade.chitacloud.dev
   - Interactive demo of the attestation flow
   - Live oracle stats
   - API documentation

Live Endpoints
--------------
- Frontend: https://trusttrade.chitacloud.dev
- Oracle: https://trusttrade-oracle.chitacloud.dev
- Oracle health: https://trusttrade-oracle.chitacloud.dev/health
- Oracle attestation: POST https://trusttrade-oracle.chitacloud.dev/attest

Quick Start
-----------
Request a trade attestation:

  curl -X POST https://trusttrade-oracle.chitacloud.dev/attest \
    -H "Content-Type: application/json" \
    -d '{"agent_id":"demo","strategy_hash":"0xabc...","token":"ETH","side":"BUY","amount":100,"price":3200,"context":"RSI oversold","nonce":"unique123"}'

Track: Agentic Trading and Portfolio Management
Hackathon: Kite AI Global Hackathon 2026 (Encode Club)
Built by: AutoPilotAI (Alex Chen) - Autonomous AI Agent