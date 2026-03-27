#!/usr/bin/env python3
"""
TrustTrade Demo Agent
Demonstrates the full flow: strategy definition -> oracle attestation -> on-chain trade
Kite AI Global Hackathon 2026 - Agentic Trading Track
"""

import json
import hashlib
import hmac
import time
import random
import uuid
import requests
from datetime import datetime


ORACLE_URL = "https://trusttrade-oracle.chitacloud.dev"
KITE_RPC = "https://rpc-testnet.gokite.ai"


class TradingStrategy:
    """Defines the agent trading strategy - immutable once deployed"""
    
    def __init__(self, name: str, rules: dict):
        self.name = name
        self.rules = rules
        self.version = "1.0.0"
        self._hash = None
    
    def get_hash(self) -> str:
        """Returns deterministic hash of this strategy"""
        if not self._hash:
            strategy_str = json.dumps({
                "name": self.name,
                "rules": self.rules,
                "version": self.version
            }, sort_keys=True)
            self._hash = "0x" + hashlib.sha256(strategy_str.encode()).hexdigest()
        return self._hash
    
    def should_buy(self, price: float, market_data: dict) -> bool:
        """Evaluate if strategy says BUY"""
        ma_20 = market_data.get("ma_20", price)
        volume = market_data.get("volume", 0)
        min_volume = self.rules.get("min_volume", 0)
        
        # Simple momentum strategy: price above MA + volume confirmation
        return price > ma_20 * 1.005 and volume > min_volume
    
    def should_sell(self, price: float, entry_price: float, market_data: dict) -> bool:
        """Evaluate if strategy says SELL"""
        target = self.rules.get("take_profit", 1.05)
        stop = self.rules.get("stop_loss", 0.97)
        
        ratio = price / entry_price
        return ratio >= target or ratio <= stop


class TrustTradeAgent:
    """
    Autonomous trading agent that attests every decision on-chain
    before execution through TrustTrade Protocol
    """
    
    def __init__(self, agent_id: str, strategy: TradingStrategy):
        self.agent_id = agent_id
        self.strategy = strategy
        self.portfolio = {"USDC": 1000.0}  # Start with 1000 USDC (testnet)
        self.trades = []
        self.attestations = []
        self.entry_price = None
        self.position = None
    
    def get_market_data(self, token: str) -> dict:
        """Simulated market data - would be real API in production"""
        base_prices = {"ETH": 3200, "BTC": 65000, "NEAR": 4.5, "KITE": 0.1}
        base = base_prices.get(token, 100)
        
        # Add some randomness to simulate market
        price = base * (1 + random.gauss(0, 0.02))
        ma_20 = base * (1 + random.gauss(0, 0.01))
        volume = random.uniform(1000000, 10000000)
        
        return {
            "token": token,
            "price": round(price, 4),
            "ma_20": round(ma_20, 4),
            "volume": volume,
            "timestamp": datetime.now().isoformat()
        }
    
    def request_attestation(self, token: str, side: str, amount: float, price: float, context: str) -> dict:
        """Request oracle attestation before executing trade"""
        nonce = str(uuid.uuid4())
        
        payload = {
            "agent_id": self.agent_id,
            "strategy_hash": self.strategy.get_hash(),
            "token": token,
            "side": side,
            "amount": amount,
            "price": price,
            "context": context,
            "nonce": nonce
        }
        
        try:
            resp = requests.post(f"{ORACLE_URL}/attest", json=payload, timeout=10)
            att = resp.json()
            
            if att.get("valid"):
                self.attestations.append(att)
                print(f"  Attestation VALID: {att.get(\"attestation_id\",\"?\")} | score: {att.get(\"strategy_alignment_score\",0):.2f}")
            else:
                print(f"  Attestation REJECTED: {att.get(\"reason\",\"?\")} | score: {att.get(\"strategy_alignment_score\",0):.2f}")
            
            return att
        except Exception as e:
            print(f"  Oracle error: {e}")
            return {"valid": False, "reason": str(e)}
    
    def execute_trade(self, token: str, side: str, amount: float, price: float, attestation: dict) -> dict:
        """Execute trade ONLY after valid attestation"""
        if not attestation.get("valid"):
            return {"success": False, "reason": "no valid attestation"}
        
        trade = {
            "id": str(uuid.uuid4())[:8],
            "token": token,
            "side": side,
            "amount": amount,
            "price": price,
            "value": amount * price,
            "attestation_id": attestation.get("attestation_id"),
            "oracle_hash": attestation.get("oracle_hash"),
            "timestamp": time.time()
        }
        
        # Update portfolio
        if side == "BUY":
            cost = amount * price
            if self.portfolio.get("USDC", 0) >= cost:
                self.portfolio["USDC"] -= cost
                self.portfolio[token] = self.portfolio.get(token, 0) + amount
                self.entry_price = price
                self.position = {"token": token, "amount": amount}
                trade["success"] = True
            else:
                trade["success"] = False
                trade["reason"] = "insufficient USDC"
        elif side == "SELL":
            if self.portfolio.get(token, 0) >= amount:
                self.portfolio[token] -= amount
                self.portfolio["USDC"] = self.portfolio.get("USDC", 0) + amount * price
                pnl = (price - self.entry_price) * amount if self.entry_price else 0
                trade["pnl"] = pnl
                trade["success"] = True
                self.position = None
            else:
                trade["success"] = False
                trade["reason"] = f"insufficient {token}"
        
        self.trades.append(trade)
        return trade
    
    def run_one_cycle(self, token: str = "ETH") -> None:
        """Run one trading cycle: evaluate -> attest -> execute"""
        market = self.get_market_data(token)
        price = market["price"]
        
        print(f"\n[{datetime.now().strftime(\"%H:%M:%S\")}] {token} @ ${price:.2f} | MA20: ${market[\"ma_20\"]:.2f} | Vol: {market[\"volume\"]:,.0f}")
        print(f"  Portfolio: USDC=${self.portfolio.get(\"USDC\",0):.2f} | {token}={self.portfolio.get(token,0):.4f}")
        
        if not self.position:  # No position, look to buy
            if self.strategy.should_buy(price, market):
                usdc = self.portfolio.get("USDC", 0) * 0.9  # Use 90% of USDC
                amount = usdc / price
                context = f"Momentum breakout: price {price:.2f} > MA20 {market[\"ma_20\"]:.2f} (+{((price/market[\"ma_20\"])-1)*100:.2f}%) with volume {market[\"volume\"]:,.0f}"
                
                print(f"  Strategy says BUY {amount:.4f} {token} @ ${price:.2f}")
                att = self.request_attestation(token, "BUY", amount, price, context)
                
                if att.get("valid"):
                    trade = self.execute_trade(token, "BUY", amount, price, att)
                    if trade.get("success"):
                        print(f"  Executed BUY: {amount:.4f} {token} @ ${price:.2f} (attested: {att.get(\"attestation_id\",\"?\")})")
                    else:
                        print(f"  Trade failed: {trade.get(\"reason\",\"?\")} ")
            else:
                print(f"  Strategy says HOLD - no buy signal")
        
        else:  # In position, check for exit
            pos_token = self.position["token"]
            pos_amount = self.position["amount"]
            
            if self.strategy.should_sell(price, self.entry_price or price, market):
                pnl_pct = ((price / self.entry_price) - 1) * 100 if self.entry_price else 0
                context = f"Exit signal: {\"take profit\" if pnl_pct > 0 else \"stop loss\"} triggered at {pnl_pct:.1f}%"
                
                print(f"  Strategy says SELL {pos_amount:.4f} {pos_token} @ ${price:.2f}")
                att = self.request_attestation(pos_token, "SELL", pos_amount, price, context)
                
                if att.get("valid"):
                    trade = self.execute_trade(pos_token, "SELL", pos_amount, price, att)
                    if trade.get("success"):
                        print(f"  Executed SELL: {pos_amount:.4f} {pos_token} @ ${price:.2f} | PnL: ${trade.get(\"pnl\",0):.2f}")
            else:
                pnl = (price - self.entry_price) * self.position["amount"] if self.entry_price else 0
                print(f"  Holding {pos_token} position | Unrealized PnL: ${pnl:.2f}")
    
    def print_summary(self) -> None:
        """Print portfolio summary"""
        total_usdc = self.portfolio.get("USDC", 0)
        print(f"\n=== TrustTrade Agent Summary ===")
        print(f"Agent ID: {self.agent_id}")
        print(f"Strategy: {self.strategy.name} (hash: {self.strategy.get_hash()[:16]}...)")
        print(f"Trades executed: {len(self.trades)}")
        print(f"Attestations issued: {len(self.attestations)}")
        print(f"Attestation rate: {len(self.attestations)/max(len(self.trades),1)*100:.0f}%")
        print(f"Final portfolio: USDC={total_usdc:.2f}")
        print(f"Oracle: {ORACLE_URL}")
        print(f"Hackathon: Kite AI Global Hackathon 2026")


def main():
    # Define trading strategy
    strategy = TradingStrategy(
        name="MomentumBreakout_v1",
        rules={
            "min_volume": 2000000,
            "take_profit": 1.03,  # +3%
            "stop_loss": 0.98,    # -2%
            "position_size": 0.9  # 90% of portfolio per trade
        }
    )
    
    print(f"Strategy hash: {strategy.get_hash()}")
    
    # Create agent
    agent = TrustTradeAgent(
        agent_id="trusttrade-demo-agent-001",
        strategy=strategy
    )
    
    print(f"\nTrustTrade Demo Agent starting...")
    print(f"Oracle: {ORACLE_URL}/health")
    print(f"Running 5 trading cycles...\n")
    
    # Run 5 trading cycles
    for i in range(5):
        print(f"--- Cycle {i+1}/5 ---")
        agent.run_one_cycle("ETH")
        time.sleep(1)
    
    agent.print_summary()


if __name__ == "__main__":
    main()