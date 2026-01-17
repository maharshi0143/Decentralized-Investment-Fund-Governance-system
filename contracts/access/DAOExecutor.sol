// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "../lib/@openzeppelin/contracts/governance/TimelockController.sol";

/**
 * @title DAOExecutor (Timelock)
 * @dev Timelock controller for CryptoVentures DAO.
 * Enforces execution delays for governance proposals.
 */
contract DAOExecutor is TimelockController {
    /**
     * @dev Initializes the timelock.
     * @param minDelay Initial minimum delay (can be 0 if controlled by Governor who enforces its own delays).
     * @param proposers List of addresses allowed to propose (typically the Governor).
     * @param executors List of addresses allowed to execute (can be anyone).
     * @param admin The admin address.
     */
    constructor(
        uint256 minDelay,
        address[] memory proposers,
        address[] memory executors,
        address admin
    ) TimelockController(minDelay, proposers, executors, admin) {}
}
