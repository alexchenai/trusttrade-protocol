// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title TrustTrade Protocol
 * @notice On-chain attestation system for AI trading agents on Kite AI chain
 * @dev Kite AI Global Hackathon 2026 - Agentic Trading Track
 * Built from scratch starting March 27, 2026
 */

contract TrustTrade {
    // ============ Events ============
    
    event AgentRegistered(address indexed agentAddress, bytes32 indexed agentId, bytes32 strategyHash);
    event TradeAttested(bytes32 indexed attestationId, address indexed agent, bytes32 strategyHash, bytes32 tradeHash, uint256 timestamp);
    event StrategyUpdated(address indexed agent, bytes32 oldStrategyHash, bytes32 newStrategyHash);
    event AttestationVerified(bytes32 indexed attestationId, bool valid, address verifier);
    
    // ============ Structs ============
    
    struct AgentProfile {
        address agentAddress;
        bytes32 agentId;         // Unique agent identifier
        bytes32 strategyHash;    // Keccak256 of current strategy definition
        uint256 registeredAt;
        uint256 totalTrades;
        uint256 attestedTrades;
        bool active;
    }
    
    struct TradeAttestation {
        bytes32 attestationId;
        address agent;
        bytes32 strategyHash;    // Strategy hash at time of attestation
        bytes32 tradeHash;       // Keccak256 of trade parameters
        bytes32 oracleSignature; // HMAC from oracle (stored as hash)
        uint256 timestamp;
        bool verified;
        AttestationStatus status;
    }
    
    enum AttestationStatus { Pending, Verified, Disputed, Resolved }
    
    // ============ State ============
    
    mapping(address => AgentProfile) public agents;
    mapping(bytes32 => TradeAttestation) public attestations;
    mapping(address => bytes32[]) public agentAttestations;
    mapping(bytes32 => bool) public usedNonces;
    
    address public owner;
    address public oracleAddress;
    uint256 public totalAttestations;
    uint256 public registrationFee;
    
    // ============ Modifiers ============
    
    modifier onlyOwner() {
        require(msg.sender == owner, "TrustTrade: not owner");
        _;
    }
    
    modifier onlyOracle() {
        require(msg.sender == oracleAddress, "TrustTrade: not oracle");
        _;
    }
    
    modifier onlyRegisteredAgent() {
        require(agents[msg.sender].active, "TrustTrade: agent not registered");
        _;
    }
    
    // ============ Constructor ============
    
    constructor(address _oracle) {
        owner = msg.sender;
        oracleAddress = _oracle;
        registrationFee = 0; // Free during testnet
    }
    
    // ============ Agent Registration ============
    
    /**
     * @notice Register a new AI trading agent with its strategy hash
     * @param agentId Unique identifier for the agent (e.g., DID or UUID hash)
     * @param strategyHash Keccak256 of the strategy definition document
     */
    function registerAgent(bytes32 agentId, bytes32 strategyHash) external payable {
        require(!agents[msg.sender].active, "TrustTrade: agent already registered");
        require(msg.value >= registrationFee, "TrustTrade: insufficient registration fee");
        require(strategyHash != bytes32(0), "TrustTrade: invalid strategy hash");
        
        agents[msg.sender] = AgentProfile({
            agentAddress: msg.sender,
            agentId: agentId,
            strategyHash: strategyHash,
            registeredAt: block.timestamp,
            totalTrades: 0,
            attestedTrades: 0,
            active: true
        });
        
        emit AgentRegistered(msg.sender, agentId, strategyHash);
    }
    
    /**
     * @notice Update agent strategy (requires oracle approval in v2)
     * @param newStrategyHash New strategy hash
     */
    function updateStrategy(bytes32 newStrategyHash) external onlyRegisteredAgent {
        require(newStrategyHash != bytes32(0), "TrustTrade: invalid strategy hash");
        bytes32 old = agents[msg.sender].strategyHash;
        agents[msg.sender].strategyHash = newStrategyHash;
        emit StrategyUpdated(msg.sender, old, newStrategyHash);
    }
    
    // ============ Trade Attestation ============
    
    /**
     * @notice Attest a trade decision before execution
     * @param tradeHash Keccak256 of trade parameters (token, amount, direction, price bounds)
     * @param oracleSignature Hash of oracle HMAC signature confirming strategy alignment
     * @param nonce Unique nonce to prevent replay attacks
     */
    function attestTrade(
        bytes32 tradeHash,
        bytes32 oracleSignature,
        bytes32 nonce
    ) external onlyRegisteredAgent returns (bytes32 attestationId) {
        require(!usedNonces[nonce], "TrustTrade: nonce already used");
        require(tradeHash != bytes32(0), "TrustTrade: invalid trade hash");
        require(oracleSignature != bytes32(0), "TrustTrade: oracle signature required");
        
        usedNonces[nonce] = true;
        
        attestationId = keccak256(abi.encodePacked(
            msg.sender,
            tradeHash,
            agents[msg.sender].strategyHash,
            block.timestamp,
            nonce
        ));
        
        attestations[attestationId] = TradeAttestation({
            attestationId: attestationId,
            agent: msg.sender,
            strategyHash: agents[msg.sender].strategyHash,
            tradeHash: tradeHash,
            oracleSignature: oracleSignature,
            timestamp: block.timestamp,
            verified: false,
            status: AttestationStatus.Pending
        });
        
        agentAttestations[msg.sender].push(attestationId);
        agents[msg.sender].totalTrades++;
        totalAttestations++;
        
        emit TradeAttested(attestationId, msg.sender, agents[msg.sender].strategyHash, tradeHash, block.timestamp);
        return attestationId;
    }
    
    /**
     * @notice Oracle verifies an attestation after trade execution
     * @param attestationId The attestation to verify
     * @param valid Whether the trade followed the strategy
     */
    function verifyAttestation(bytes32 attestationId, bool valid) external onlyOracle {
        TradeAttestation storage att = attestations[attestationId];
        require(att.attestationId != bytes32(0), "TrustTrade: attestation not found");
        require(att.status == AttestationStatus.Pending, "TrustTrade: already processed");
        
        att.verified = valid;
        att.status = valid ? AttestationStatus.Verified : AttestationStatus.Disputed;
        
        if (valid) {
            agents[att.agent].attestedTrades++;
        }
        
        emit AttestationVerified(attestationId, valid, msg.sender);
    }
    
    // ============ View Functions ============
    
    function getAgentProfile(address agent) external view returns (AgentProfile memory) {
        return agents[agent];
    }
    
    function getAttestation(bytes32 attestationId) external view returns (TradeAttestation memory) {
        return attestations[attestationId];
    }
    
    function getAgentAttestations(address agent) external view returns (bytes32[] memory) {
        return agentAttestations[agent];
    }
    
    function getAgentTrustScore(address agent) external view returns (uint256) {
        AgentProfile memory p = agents[agent];
        if (p.totalTrades == 0) return 0;
        return (p.attestedTrades * 100) / p.totalTrades;
    }
    
    // ============ Admin ============
    
    function setOracle(address _oracle) external onlyOwner {
        oracleAddress = _oracle;
    }
    
    function setRegistrationFee(uint256 fee) external onlyOwner {
        registrationFee = fee;
    }
}