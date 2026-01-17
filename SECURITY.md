# Security Considerations & Threat Model

## Overview
This document outlines the security measures, access control policies, and potential threat vectors for the CryptoVentures DAO.

## Roles & Access Control

| Logic Contract | Role | Privileges | Assigned To |
| :--- | :--- | :--- | :--- |
| **Treasury** | `EXECUTOR_ROLE` | Allocation, Release Funds | `DAOExecutor` (Timelock) |
| **Treasury** | `TOKEN_ROLE` | Withdraw (Redeem) | `CVDToken` |
| **Treasury** | `DEFAULT_ADMIN` | Grant/Revoke Roles | Deployer (Renounce in Prod) |
| **Timelock** | `PROPOSER_ROLE` | Schedule Ops | `CryptoVenturesDAO` (Governor) |
| **Timelock** | `EXECUTOR_ROLE` | Execute Ops | `address(0)` (Anyone) |
| **Timelock** | `TIMELOCK_ADMIN` | Administer Timelock | Deployer (Renounce in Prod) |

## Threat Model & Mitigations

### 1. Whale Dominance
**Threat**: A single large capital holder dictates all outcomes. <br>
**Mitigation**: **Quadratic Voting**. Voting power is the square root of the token balance. To get 10x the voting power, an attacker needs 100x the capital. This makes attacking the governance prohibitively expensive.

### 2. Malicious Proposals (Treasury Draining)
**Threat**: A proposal to send all ETH to an attacker. <br>
**Mitigation**:
- **Timelock Delays**: "High Conviction" (large spend) proposals have a 7-day delay. This gives users time to Exit (ragequit) if a malicious proposal passes.
- **Allocation Limits**: The Treasury requires funds to be pre-allocated to a category (OpEx, Experimental) before release. A proposal cannot simply "send ETH"; it must respect the budget or pass a preliminary proposal to change allocations, increasing the attack duration.

### 3. Reentrancy
**Threat**: Recursive calls during ETH transfers. <br>
**Mitigation**:
- `ReentrancyGuard` (OpenZeppelin) is used on all `Treasury` functions that transfer ETH (`withdraw`, `releaseFunds`).
- Checks-Effects-Interactions pattern is followed.

### 4. Shadow State Desynchronization
**Threat**: The Governor maintains `proposalConfigs` (delays) separately from the Timelock. <br>
**Mitigation**: The Governor is the *only* proposer to the Timelock. The Timelock's `minDelay` is 0, trusting the Governor to enforce the logic in `queue` / `_queueOperations`. Direct interaction with the Timelock bypasses this, but `PROPOSER_ROLE` is restricted.

## Audit Status
**status**: ⚠️ **UNAUDITED** ⚠️ <br>
This system has not undergone a professional security audit. Use at your own risk.
