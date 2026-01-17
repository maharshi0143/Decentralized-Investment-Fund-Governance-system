# CryptoVentures DAO Governance System

A decentralized governance system for an investment fund, built with OpenZeppelin 5.0 and Hardhat. The system features Quadratic Voting to mitigate whale dominance, Typed Proposals for tiered governance, and a secure Timelock-controlled Treasury.

## 🚀 Features

### 1. **Quadratic Voting (Whale Mitigation)**
- **Mechanism**: Voting power is calculated as the `SquareRoot(Token Balance)`.
- **Impact**: Reduces the influence of large holders. A user with 100 tokens has 10 votes, while a user with 10,000 tokens has 100 votes (10x power for 100x stake).
- **Implementation**: Custom override of `getVotes` and `getPastVotes` in `CVDToken.sol`, and corresponding Quorum logic in `CryptoVenturesDAO.sol`.

### 2. **Typed Governance Proposals**
Proposals are categorized into three types with distinct security parameters:

| Proposal Type | Quorum (% of Quadratic Supply) | Execution Delay | Use Case |
| :--- | :--- | :--- | :--- |
| **Operational** | 4% | 1 Day | Routine expenses, maintenance |
| **Experimental** | 10% | 3 Days | High-risk, low-budget trials |
| **High Conviction** | 20% | 7 Days | Major investments, protocol upgrades |

### 3. **Secure Treasury**
- **Fund separation**: Funds are held in a dedicated `Treasury.sol` contract.
- **Role-based Access**:
  - `EXECUTOR_ROLE` (Timelock): Can allocate budgets and release funds.
  - `TOKEN_ROLE` (CVDToken): Can withdraw user funds upon token burning.

## 🏗 Architecture

### Directory Structure
- **`contracts/governance/`**: Core governance logic (Governor, Token).
- **`contracts/treasury/`**: Funds management.
- **`contracts/access/`**: Access control (Timelock).
- **`contracts/interfaces/`**: (If any)

### Contracts
- **`governance/CVDToken.sol`**: ERC20 Governance Token.
  - Users deposit ETH to mint CVD 1:1.
  - Users can burn CVD to withdraw ETH 1:1.
  - Implements Quadratic Voting logic.
- **`governance/CryptoVenturesDAO.sol`**: The Governor.
  - Manages proposal lifecycle (Propose, Vote, Queue, Execute).
  - Uses a **Shadow State** mechanism to enforce specific delays for different proposal types, overcoming standard Timelock limitations.
- **`access/DAOExecutor.sol`**: Timelock Controller.
  - Enforces the time delay before execution.
- **`treasury/Treasury.sol`**: Holds the ETH.

### Architecture Diagram
```mermaid
graph TD
    User((User)) -->|Deposit ETH| CVDToken
    User -->|Propose/Vote| Governor
    CVDToken -->|Mint CVD| User
    Governor -->|Queue/Execute| Timelock
    Timelock -->|Release Funds| Treasury
    Treasury -->|Transfer ETH| External[External Protocol/Recipient]
    CVDToken -- Voting Power (Sqrt) --> Governor
```

## 🛠 Setup & Installation

**Prerequisites**: Node.js v18+, NPM.

1.  **Clone the Repository**
    ```bash
    git clone <repo-url>
    cd crypto-ventures-dao
    ```

2.  **Install Dependencies**
    ```bash
    npm install
    ```

3.  **Configure Environment**
    Copy the example environment file:
    ```bash
    cp .env.example .env
    ```
    *Note: The project comes with a Hardhat configuration ready for local testing.*

## 🧪 Testing

The project includes a comprehensive integration test suite covering the full proposal lifecycle, quadratic voting math, and edge cases.

```bash
npx hardhat test
```

**What is tested?**
- ETH ↔ Token Conversion.
- Quadratic Voting Power calculation (Delegate 100 -> Get 10 Votes).
- Proposal creation for all types.
- Quorum validation.
- Execution Delay enforcement (High Conviction cannot execute early).

## ⛓ Deployment

To deploy the entire system to a local Hardhat network and seed it with test data (users, delegated votes, sample proposal):

```bash
npx hardhat run scripts/deploy.js
```

**Output:**
- Deploys Treasury, Token, Timelock, and Governor.
- Sets up Roles.
- Deposits ETH for test users and delegates votes.
- Creates a test "Operational" proposal.

## 📜 Usage Examples

### Creating a High Conviction Proposal (7 Day Delay)
```javascript
// JavaScript / Hardhat Ethers
await governor.proposeTyped(
    [treasuryAddress],
    [0], // Value
    [calldata],
    "Invest 500 ETH in Protocol X",
    2 // ProposalType.HighConviction
);
```

### Delegation
Users **must** delegate to themselves (or others) to activate their voting power.
```javascript
await token.delegate(userAddress);
```

## 🔒 Security Considerations
- **Transient Storage**: The project utilizes OpenZeppelin 5.4.0 and the `cancun` EVM version to leverage transient storage for reentrancy guards and optimization.
- **Access Control**: Strict role separation ensures no single contract has unchecked power.
- **Auditing**: This is a submission project and has not been audited. Use with caution in production.

## 🎥 Video Demo
*(Add your video demo link here)*
