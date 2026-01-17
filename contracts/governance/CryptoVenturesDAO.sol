// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "../lib/@openzeppelin/contracts/governance/Governor.sol";
import "../lib/@openzeppelin/contracts/governance/extensions/GovernorSettings.sol";
import "../lib/@openzeppelin/contracts/governance/extensions/GovernorCountingSimple.sol";
import "../lib/@openzeppelin/contracts/governance/extensions/GovernorVotes.sol";
import "../lib/@openzeppelin/contracts/governance/extensions/GovernorTimelockControl.sol";
import "../lib/@openzeppelin/contracts/utils/math/Math.sol";
import "../lib/@openzeppelin/contracts/utils/math/SafeCast.sol";

/**
 * @title CryptoVenturesDAO
 * @dev Governor contract for CryptoVentures DAO.
 * Supports 3 Proposal Types with varying Quorums and Timelock Delays.
 */
contract CryptoVenturesDAO is Governor, GovernorSettings, GovernorCountingSimple, GovernorVotes, GovernorTimelockControl {
    using Math for uint256;

    /// @notice Defines the type of proposal, affecting quorum and delay.
    enum ProposalType { Operational, Experimental, HighConviction }

    struct ProposalConfig {
        ProposalType pType;
        uint256 creationTime;
    }

    /// @notice Maps proposal ID to its configuration (type and time).
    mapping(uint256 => ProposalConfig) public proposalConfigs;
    
    // Shadow mapping for Timelock Control logic since base is private
    mapping(uint256 => bytes32) private _timelockIds;

    // Configuration
    uint256 public constant BP_OPERATIONAL = 400; // 4%
    uint256 public constant BP_EXPERIMENTAL = 1000; // 10%
    uint256 public constant BP_HIGH_CONVICTION = 2000; // 20%

    uint256 public constant DELAY_OPERATIONAL = 1 days;
    uint256 public constant DELAY_EXPERIMENTAL = 3 days;
    uint256 public constant DELAY_HIGH_CONVICTION = 7 days;

    constructor(IVotes _token, TimelockController _timelock)
        Governor("CryptoVenturesDAO")
        GovernorSettings(1 days, 1 weeks, 10e9) 
        GovernorVotes(_token)
        GovernorTimelockControl(_timelock)
    {}

    /**
     * @notice Creates a proposal with a specific type.
     * @param targets Array of target addresses.
     * @param values Array of ETH values.
     * @param calldatas Array of calldata bytes.
     * @param description String description.
     * @param pType The ProposalType (Operational, Experimental, HighConviction).
     * @return proposalId The ID of the created proposal.
     */
    function proposeTyped(
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory calldatas,
        string memory description,
        ProposalType pType
    ) public returns (uint256) {
        uint256 proposalId = super.propose(targets, values, calldatas, description);
        proposalConfigs[proposalId] = ProposalConfig(pType, block.timestamp);
        return proposalId;
    }

    function propose(
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory calldatas,
        string memory description
    ) public override(Governor) returns (uint256) {
        uint256 proposalId = super.propose(targets, values, calldatas, description);
        proposalConfigs[proposalId] = ProposalConfig(ProposalType.HighConviction, block.timestamp);
        return proposalId;
    }

    // Quadratic Quorum Logic
    function _quorumReached(uint256 proposalId) internal view override(Governor, GovernorCountingSimple) returns (bool) {
        ProposalType pType = proposalConfigs[proposalId].pType;
        uint256 requiredBp = BP_HIGH_CONVICTION;
        
        if (pType == ProposalType.Operational) requiredBp = BP_OPERATIONAL;
        else if (pType == ProposalType.Experimental) requiredBp = BP_EXPERIMENTAL;
        
        uint256 snapshot = proposalSnapshot(proposalId);
        uint256 totalSupply = token().getPastTotalSupply(snapshot);
        
        uint256 requiredVotes = (Math.sqrt(totalSupply) * requiredBp) / 10000;
        
        (uint256 againstVotes, uint256 forVotes, uint256 abstainVotes) = proposalVotes(proposalId);
        return (againstVotes + forVotes + abstainVotes) >= requiredVotes;
    }

    // --- Timelock Logic Re-implementation for Variable Delay ---

    function _timelockSaltCustom(bytes32 descriptionHash) private view returns (bytes32) {
        return bytes20(address(this)) ^ descriptionHash;
    }

    // Override queue to call internal
    function queue(
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory calldatas,
        bytes32 descriptionHash
    ) public override(Governor) returns (uint256) {
        return super.queue(targets, values, calldatas, descriptionHash);
    }
    
    // Custom Queue Operations
    function _queueOperations(uint256 proposalId, address[] memory targets, uint256[] memory values, bytes[] memory calldatas, bytes32 descriptionHash) internal override(Governor, GovernorTimelockControl) returns (uint48) {
        uint256 delay = DELAY_HIGH_CONVICTION;
        ProposalType pType = proposalConfigs[proposalId].pType;
        if (pType == ProposalType.Operational) delay = DELAY_OPERATIONAL;
        else if (pType == ProposalType.Experimental) delay = DELAY_EXPERIMENTAL;
        
        TimelockController tLock = TimelockController(payable(timelock()));
        require(delay >= tLock.getMinDelay(), "Delay < MinDelay");
        
        bytes32 salt = _timelockSaltCustom(descriptionHash);
        _timelockIds[proposalId] = tLock.hashOperationBatch(targets, values, calldatas, 0, salt);
        tLock.scheduleBatch(targets, values, calldatas, 0, salt, delay);
        
        return SafeCast.toUint48(block.timestamp + delay);
    }

    // Custom Execute Operations
    function _executeOperations(uint256 proposalId, address[] memory targets, uint256[] memory values, bytes[] memory calldatas, bytes32 descriptionHash) internal override(Governor, GovernorTimelockControl) {
        TimelockController tLock = TimelockController(payable(timelock()));
        bytes32 salt = _timelockSaltCustom(descriptionHash);
        
        tLock.executeBatch{value: msg.value}(targets, values, calldatas, 0, salt);
        delete _timelockIds[proposalId];
    }

    // Custom Cancel
    function _cancel(address[] memory targets, uint256[] memory values, bytes[] memory calldatas, bytes32 descriptionHash) internal override(Governor, GovernorTimelockControl) returns (uint256) {
        uint256 proposalId = super._cancel(targets, values, calldatas, descriptionHash);

        bytes32 timelockId = _timelockIds[proposalId];
        if (timelockId != 0) {
            TimelockController(payable(timelock())).cancel(timelockId);
            delete _timelockIds[proposalId];
        }

        return proposalId;
    }

    // Custom State Logic to handle missing IDs in Base map
    function state(uint256 proposalId) public view override(Governor, GovernorTimelockControl) returns (ProposalState) {
        ProposalState s = super.state(proposalId);

        if (s == ProposalState.Canceled) {
             bytes32 queueid = _timelockIds[proposalId];
             if (queueid != 0) {
                 TimelockController tLock = TimelockController(payable(timelock()));
                 if (tLock.isOperationPending(queueid)) {
                     return ProposalState.Queued;
                 } else if (tLock.isOperationDone(queueid)) {
                     return ProposalState.Executed;
                 }
                 return ProposalState.Canceled;
             } else {
                 if (block.timestamp > proposalDeadline(proposalId)) {
                     if (_quorumReached(proposalId) && _voteSucceeded(proposalId)) {
                          // Check if executed? (Cannot easily check without ID or event logs).
                          // But if it was Succeeded and we are here, it means it wasn't cancelled by us.
                          return ProposalState.Succeeded;
                     }
                 }
             }
        }
        return s;
    }

    // Required Overrides for Ambiguity

    function votingDelay() public view override(Governor, GovernorSettings) returns (uint256) {
        return super.votingDelay();
    }

    function votingPeriod() public view override(Governor, GovernorSettings) returns (uint256) {
        return super.votingPeriod();
    }

    function quorum(uint256 timepoint) public view override returns (uint256) {
        return 0;
    }

    function proposalNeedsQueuing(uint256 proposalId) public view override(Governor, GovernorTimelockControl) returns (bool) {
        return super.proposalNeedsQueuing(proposalId);
    }

    function proposalThreshold() public view override(Governor, GovernorSettings) returns (uint256) {
        return super.proposalThreshold();
    }

    function _executor() internal view override(Governor, GovernorTimelockControl) returns (address) {
        return super._executor();
    }
}
