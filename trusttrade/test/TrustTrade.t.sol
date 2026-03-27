// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/TrustTrade.sol";

contract TrustTradeTest is Test {
    TrustTrade public trustTrade;
    address public owner;
    address public oracle;
    address public agent1;
    address public agent2;

    function setUp() public {
        owner = address(this);
        oracle = address(0x1);
        agent1 = address(0x2);
        agent2 = address(0x3);
        
        trustTrade = new TrustTrade(oracle);
    }

    function testRegisterAgent() public {
        bytes32 agentId = keccak256("agent1");
        bytes32 strategyHash = keccak256("buy_low_sell_high_v1");
        
        vm.prank(agent1);
        trustTrade.registerAgent(agentId, strategyHash);
        
        TrustTrade.AgentProfile memory profile = trustTrade.getAgentProfile(agent1);
        assertEq(profile.agentAddress, agent1);
        assertEq(profile.agentId, agentId);
        assertEq(profile.strategyHash, strategyHash);
        assertTrue(profile.active);
    }

    function testAttestTrade() public {
        // Register agent first
        bytes32 agentId = keccak256("agent1");
        bytes32 strategyHash = keccak256("momentum_strategy_v2");
        
        vm.prank(agent1);
        trustTrade.registerAgent(agentId, strategyHash);
        
        // Attest a trade
        bytes32 tradeHash = keccak256(abi.encodePacked("BUY", "ETH", uint256(1 ether), uint256(3000)));
        bytes32 oracleSig = keccak256("oracle_hmac_signature_123");
        bytes32 nonce = keccak256("unique_nonce_1");
        
        vm.prank(agent1);
        bytes32 attestationId = trustTrade.attestTrade(tradeHash, oracleSig, nonce);
        
        TrustTrade.TradeAttestation memory att = trustTrade.getAttestation(attestationId);
        assertEq(att.agent, agent1);
        assertEq(att.tradeHash, tradeHash);
        assertEq(att.strategyHash, strategyHash);
        assertEq(uint(att.status), uint(TrustTrade.AttestationStatus.Pending));
    }

    function testVerifyAttestation() public {
        bytes32 agentId = keccak256("agent1");
        bytes32 strategyHash = keccak256("momentum_strategy_v2");
        
        vm.prank(agent1);
        trustTrade.registerAgent(agentId, strategyHash);
        
        bytes32 tradeHash = keccak256(abi.encodePacked("SELL", "BTC", uint256(0.5 ether)));
        bytes32 oracleSig = keccak256("oracle_sig_456");
        bytes32 nonce = keccak256("nonce_2");
        
        vm.prank(agent1);
        bytes32 attestationId = trustTrade.attestTrade(tradeHash, oracleSig, nonce);
        
        // Oracle verifies
        vm.prank(oracle);
        trustTrade.verifyAttestation(attestationId, true);
        
        TrustTrade.TradeAttestation memory att = trustTrade.getAttestation(attestationId);
        assertTrue(att.verified);
        assertEq(uint(att.status), uint(TrustTrade.AttestationStatus.Verified));
        
        // Trust score should be 100% after 1 verified trade
        assertEq(trustTrade.getAgentTrustScore(agent1), 100);
    }

    function testPreventReplayAttack() public {
        bytes32 agentId = keccak256("agent1");
        bytes32 strategyHash = keccak256("strategy_v1");
        
        vm.prank(agent1);
        trustTrade.registerAgent(agentId, strategyHash);
        
        bytes32 tradeHash = keccak256("trade1");
        bytes32 oracleSig = keccak256("sig1");
        bytes32 nonce = keccak256("nonce_unique");
        
        vm.prank(agent1);
        trustTrade.attestTrade(tradeHash, oracleSig, nonce);
        
        // Second attempt with same nonce should fail
        vm.prank(agent1);
        vm.expectRevert("TrustTrade: nonce already used");
        trustTrade.attestTrade(tradeHash, oracleSig, nonce);
    }

    function testTrustScore() public {
        bytes32 agentId = keccak256("agent1");
        bytes32 strategyHash = keccak256("strat");
        
        vm.prank(agent1);
        trustTrade.registerAgent(agentId, strategyHash);
        
        // Attest 3 trades
        for (uint i = 0; i < 3; i++) {
            bytes32 nonce = keccak256(abi.encodePacked("nonce", i));
            bytes32 tradeH = keccak256(abi.encodePacked("trade", i));
            bytes32 sig = keccak256(abi.encodePacked("sig", i));
            vm.prank(agent1);
            bytes32 attId = trustTrade.attestTrade(tradeH, sig, nonce);
            
            // Verify 2 of 3
            if (i < 2) {
                vm.prank(oracle);
                trustTrade.verifyAttestation(attId, true);
            }
        }
        
        // Trust score: 2 verified out of 3 total = 66%
        assertEq(trustTrade.getAgentTrustScore(agent1), 66);
    }
}