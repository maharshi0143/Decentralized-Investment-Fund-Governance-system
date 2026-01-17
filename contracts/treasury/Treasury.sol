// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "../lib/@openzeppelin/contracts/access/AccessControl.sol";
import "../lib/@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title Treasury
 * @dev Secure ETH storage for the CryptoVentures DAO.
 * Managed via Role-Based Access Control:
 * - EXECUTOR_ROLE: Can allocate budgets and release funds (Timelock).
 * - TOKEN_ROLE: Can withdraw funds for token burning (CVDToken).
 */
contract Treasury is AccessControl, ReentrancyGuard {
    bytes32 public constant EXECUTOR_ROLE = keccak256("EXECUTOR_ROLE");
    bytes32 public constant TOKEN_ROLE = keccak256("TOKEN_ROLE");

    // Fund Categories
    bytes32 public constant OP_EXPENSE = keccak256("OP_EXPENSE");
    bytes32 public constant EXPERIMENTAL = keccak256("EXPERIMENTAL");
    bytes32 public constant HIGH_CONVICTION = keccak256("HIGH_CONVICTION");

    mapping(bytes32 => uint256) public allocations;
    uint256 public totalAllocated;

    event Deposit(address indexed sender, uint256 amount);
    event Withdrawal(address indexed recipient, uint256 amount);
    event AllocationChanged(bytes32 indexed category, uint256 amount);
    event FundsReleased(bytes32 indexed category, address indexed recipient, uint256 amount);

    /**
     * @dev Grants default admin role to deployer.
     */
    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
    }

    /**
     * @dev Allows contract to receive ETH. Emits Deposit event.
     */
    receive() external payable {
        emit Deposit(msg.sender, msg.value);
    }

    /**
     * @notice Sets the budget allocation for a specific category.
     * @dev Only callable by EXECUTOR_ROLE (Timelock).
     * @param category The category hash (e.g., OP_EXPENSE).
     * @param amount The new allocation limit.
     */
    function setAllocation(bytes32 category, uint256 amount) external onlyRole(EXECUTOR_ROLE) {
        allocations[category] = amount;
        emit AllocationChanged(category, amount);
    }

    /**
     * @notice Withdraws ETH from the treasury to a recipient.
     * @dev Only callable by TOKEN_ROLE (CVDToken) during token burning.
     * @param recipient The address to receive ETH.
     * @param amount The amount of ETH to withdraw.
     */
    function withdraw(address payable recipient, uint256 amount) external nonReentrant onlyRole(TOKEN_ROLE) {
        require(address(this).balance >= amount, "Insufficient treasury balance");
        (bool success, ) = recipient.call{value: amount}("");
        require(success, "Transfer failed");
        emit Withdrawal(recipient, amount);
    }

    /**
     * @notice Releases allocated funds for a proposal execution.
     * @dev Only callable by EXECUTOR_ROLE (Timelock). Checks against category allocation.
     * @param category The funding category.
     * @param recipient The beneficiary address.
     * @param amount The amount to transfer.
     */
    function releaseFunds(bytes32 category, address payable recipient, uint256 amount) external nonReentrant onlyRole(EXECUTOR_ROLE) {
        require(allocations[category] >= amount, "Insufficient category allocation");
        require(address(this).balance >= amount, "Insufficient treasury balance");
        
        allocations[category] -= amount;
        (bool success, ) = recipient.call{value: amount}("");
        require(success, "Transfer failed");
        
        emit FundsReleased(category, recipient, amount);
    }
}
