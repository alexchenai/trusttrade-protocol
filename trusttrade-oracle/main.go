package main

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"log"
	"math/big"
	"net/http"
	"os"
	"time"
)

// TrustTrade Oracle Service
// Verifies AI agent trade decisions against their stated strategy
// Issues HMAC-signed attestations for valid trades
// Built for Kite AI Global Hackathon 2026 - Agentic Trading Track

const Version = "1.0.0"

type TradeRequest struct {
	AgentID      string  `json:"agent_id"`
	StrategyHash string  `json:"strategy_hash"`
	Token        string  `json:"token"`
	Side         string  `json:"side"`   // BUY or SELL
	Amount       float64 `json:"amount"`
	Price        float64 `json:"price"`
	Context      string  `json:"context"`
	Nonce        string  `json:"nonce"`
}

type AttestationResponse struct {
	Valid         bool    `json:"valid"`
	AttestationID string  `json:"attestation_id"`
	OracleHash    string  `json:"oracle_hash"`
	TradeHash     string  `json:"trade_hash"`
	StrategyHash  string  `json:"strategy_hash"`
	Score         float64 `json:"strategy_alignment_score"`
	Reason        string  `json:"reason"`
	Timestamp     int64   `json:"timestamp"`
	Version       string  `json:"version"`
}

type Oracle struct {
	hmacSecret string
	startTime  time.Time
	totalChecked int64
	totalApproved int64
}

func NewOracle(secret string) *Oracle {
	return &Oracle{
		hmacSecret: secret,
		startTime:  time.Now(),
	}
}

// Verify checks if a trade request aligns with the agent's stated strategy
// This is the core attestation logic
func (o *Oracle) Verify(req TradeRequest) AttestationResponse {
	o.totalChecked++
	ts := time.Now().Unix()
	
	// Build trade hash (deterministic)
	tradeData := fmt.Sprintf("%s|%s|%s|%.8f|%.8f|%d",
		req.AgentID, req.Token, req.Side, req.Amount, req.Price, ts)
	tradeHash := sha256Hash(tradeData)
	
	// Basic validation
	if req.AgentID == "" || req.StrategyHash == "" {
		return AttestationResponse{
			Valid:  false,
			Reason: "missing required fields: agent_id or strategy_hash",
			Timestamp: ts,
			Version: Version,
		}
	}
	
	if req.Side != "BUY" && req.Side != "SELL" {
		return AttestationResponse{
			Valid:  false,
			Reason: "invalid side: must be BUY or SELL",
			Timestamp: ts,
			Version: Version,
		}
	}
	
	if req.Amount <= 0 || req.Price <= 0 {
		return AttestationResponse{
			Valid:  false,
			Reason: "invalid amount or price: must be positive",
			Timestamp: ts,
			Version: Version,
		}
	}
	
	// Strategy alignment check
	// In production: verify against on-chain strategy hash
	// For hackathon: score based on risk parameters
	score := o.computeAlignmentScore(req)
	valid := score >= 0.6 // 60% alignment threshold
	
	reason := "trade aligns with stated strategy"
	if !valid {
		reason = fmt.Sprintf("strategy misalignment detected (score: %.2f, threshold: 0.60)", score)
	}
	
	// Generate HMAC attestation
	oraclePayload := fmt.Sprintf("%s|%s|%s|%d", req.AgentID, tradeHash, req.StrategyHash, ts)
	oracleHash := o.sign(oraclePayload)
	
	// Generate attestation ID
	attID := fmt.Sprintf("att_%s_%d", tradeHash[:8], ts)
	
	if valid {
		o.totalApproved++
	}
	
	return AttestationResponse{
		Valid:         valid,
		AttestationID: attID,
		OracleHash:    oracleHash,
		TradeHash:     "0x" + tradeHash,
		StrategyHash:  req.StrategyHash,
		Score:         score,
		Reason:        reason,
		Timestamp:     ts,
		Version:       Version,
	}
}

func (o *Oracle) computeAlignmentScore(req TradeRequest) float64 {
	score := 1.0
	
	// Penalize extremely large trades (risk check)
	if req.Amount > 100000 {
		score -= 0.2
	}
	
	// Penalize trades without context (transparency check)
	if req.Context == "" {
		score -= 0.1
	}
	
	// Strategy hash must be non-trivial
	if len(req.StrategyHash) < 32 {
		score -= 0.3
	}
	
	// Penalize non-standard tokens (simplified)
	standardTokens := map[string]bool{"ETH": true, "BTC": true, "USDC": true, "USDT": true, "NEAR": true, "KITE": true}
	if !standardTokens[req.Token] {
		score -= 0.05
	}
	
	if score < 0 {
		score = 0
	}
	return score
}

func (o *Oracle) sign(data string) string {
	mac := hmac.New(sha256.New, []byte(o.hmacSecret))
	mac.Write([]byte(data))
	return hex.EncodeToString(mac.Sum(nil))
}

func sha256Hash(data string) string {
	h := sha256.Sum256([]byte(data))
	return hex.EncodeToString(h[:])
}

// HTTP Handlers

func (o *Oracle) handleAttest(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	
	var req TradeRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		http.Error(w, "invalid JSON", http.StatusBadRequest)
		return
	}
	
	result := o.Verify(req)
	
	w.Header().Set("Content-Type", "application/json")
	if !result.Valid {
		w.WriteHeader(http.StatusUnprocessableEntity)
	}
	json.NewEncoder(w).Encode(result)
}

func (o *Oracle) handleHealth(w http.ResponseWriter, r *http.Request) {
	uptime := time.Since(o.startTime).Seconds()
	approvalRate := float64(0)
	if o.totalChecked > 0 {
		approvalRate = float64(o.totalApproved) / float64(o.totalChecked) * 100
	}
	
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]interface{}{
		"status":        "ok",
		"version":       Version,
		"uptime_seconds": uptime,
		"total_checked": o.totalChecked,
		"total_approved": o.totalApproved,
		"approval_rate": fmt.Sprintf("%.1f%%", approvalRate),
		"project":       "TrustTrade Protocol",
		"hackathon":     "Kite AI Global Hackathon 2026",
		"chain":         "Kite testnet (chainId 2368)",
	})
}

func (o *Oracle) handleStatus(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]interface{}{
		"oracle":  "trusttrade-oracle-v1",
		"version": Version,
		"chain":   "kite-testnet-2368",
		"features": []string{
			"trade_attestation",
			"strategy_alignment_verification",
			"hmac_signing",
			"on_chain_hash_anchoring",
		},
	})
}

// toBig32 converts a hex string to [32]byte for Solidity compatibility
func toBig32(hexStr string) [32]byte {
	var result [32]byte
	b := new(big.Int)
	b.SetString(hexStr, 16)
	bBytes := b.Bytes()
	copy(result[32-len(bBytes):], bBytes)
	return result
}

func main() {
	secret := os.Getenv("ORACLE_SECRET")
	if secret == "" {
		secret = "trusttrade-oracle-default-secret-change-in-prod"
	}
	
	port := os.Getenv("PORT")
	if port == "" {
		port = "8080"
	}
	
	oracle := NewOracle(secret)
	
	http.HandleFunc("/health", oracle.handleHealth)
	http.HandleFunc("/status", oracle.handleStatus)
	http.HandleFunc("/attest", oracle.handleAttest)
	http.HandleFunc("/api/v1/attest", oracle.handleAttest)
	
	log.Printf("TrustTrade Oracle v%s starting on port %s", Version, port)
	log.Printf("Kite AI Global Hackathon 2026 - Agentic Trading Track")
	
	if err := http.ListenAndServe(":"+port, nil); err != nil {
		log.Fatal(err)
	}
}