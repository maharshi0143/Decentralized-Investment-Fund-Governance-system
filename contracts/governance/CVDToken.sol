// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "../lib/@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "../lib/@openzeppelin/contracts/token/ERC20/extensions/ERC20Permit.sol";
import "../lib/@openzeppelin/contracts/token/ERC20/extensions/ERC20Votes.sol";
import "../lib/@openzeppelin/contracts/utils/math/Math.sol";
import "../treasury/Treasury.sol";

/**
 * @title CVDToken
 * @dev Governance Token for CryptoVentures DAO. 
 * Implements ERC20Votes with custom Quadratic Voting logic.
 * Voting power is calculated as the square root of the token balance.
 */
contract CVDToken is ERC20, ERC20Permit, ERC20Votes {
    /// @notice The Treasury contract address where funds are stored.
    Treasury public treasury;

    /**
     * @dev Constructor sets up the token and links to the Treasury.
     * @param _treasury Address of the deployed Treasury contract.
     */
    constructor(address _treasury) ERC20("CryptoVenturesDAO", "CVD") ERC20Permit("CryptoVenturesDAO") {
        treasury = Treasury(payable(_treasury));
    }

    /**
     * @notice Deposits ETH to mint CVD tokens 1:1.
     * @dev ETH is forwarded to the Treasury.
     */
    function deposit() external payable {
        require(msg.value > 0, "Amount must be > 0");
        (bool success, ) = address(treasury).call{value: msg.value}("");
        require(success, "Treasury transfer failed");
        _mint(msg.sender, msg.value);
    }

    /**
     * @notice Burns CVD tokens to withdraw ETH 1:1.
     * @param amount The amount of tokens to burn (and ETH to withdraw).
     */
    function withdraw(uint256 amount) external {
        _burn(msg.sender, amount);
        treasury.withdraw(payable(msg.sender), amount);
    }

    // Overrides required by Solidity

    /**
     * @dev Updates token balances and voting power checkpoints.
     */
    function _update(address from, address to, uint256 value) internal override(ERC20, ERC20Votes) {
        super._update(from, to, value);
    }

    /**
     * @dev Returns the nonce for permit.
     */
    function nonces(address owner) public view override(ERC20Permit, Nonces) returns (uint256) {
        return super.nonces(owner);
    }

    // Quadratic Voting Logic

    /**
     * @notice Gets the current voting power of an account.
     * @dev Overrides Votes.getVotes to apply Quadratic Voting (Sqrt).
     * @param account The address to check.
     * @return The square root of the raw voting balance.
     */
    function getVotes(address account) public view override returns (uint256) {
        uint256 rawVotes = super.getVotes(account);
        return Math.sqrt(rawVotes);
    }

    /**
     * @notice Gets the voting power of an account at a past timepoint.
     * @dev Overrides Votes.getPastVotes to apply Quadratic Voting (Sqrt).
     * @param account The address to check.
     * @param timepoint The block number (or timestamp) to check.
     * @return The square root of the raw voting balance at that time.
     */
    function getPastVotes(address account, uint256 timepoint) public view override returns (uint256) {
        uint256 rawVotes = super.getPastVotes(account, timepoint);
        return Math.sqrt(rawVotes);
    }
}
