# Protocol Architecture

## Overview
The CryptoVentures DAO is a decentralized investment fund governance system designed to be fair, secure, and flexible. It utilizes **Quadratic Voting** to mitigate whale dominance and **Typed Proposals** to allow for different governance processes based on the risk and conviction level of a proposal.

## Core Components

### 1. Governance Token (`CVDToken.sol`)
- **Standard**: ERC20, ERC20Permit, ERC20Votes.
- **Role**: Represents voting power and stake in the protocol.
- **Minting**: Users mint 1:1 by depositing ETH.
- **Burning**: Users burn to withdraw ETH 1:1.
- **Voting Power Calculation**: Implements **Quadratic Voting**.
  - `Votes = Sqrt(Token Balance)`
  - This is achieved by overriding `getVotes` and `getPastVotes`.
  - *Rationale*: Prevents large capital holders from dominating the governance process arbitrarily.

### 2. Governor (`CryptoVenturesDAO.sol`)
- **Standard**: OpenZeppelin Governor (Settings, CountingSimple, Votes, TimelockControl).
- **Extensions**: Custom "Typed Proposal" logic.
- **Mechanism**:
  - **Proposal Types**:
    1.  **Operational**: Low Quorum (4%), Short Delay (1 Day).
    2.  **Experimental**: Medium Quorum (10%), Medium Delay (3 Days).
    3.  **High Conviction**: High Quorum (20%), Long Delay (7 Days).
  - **Shadow State**: Since the base `GovernorTimelockControl` enforces a single `minDelay`, this contract maintains a mapping of `proposalId => ProposalConfig` to enforce custom quorums and custom execution delays before queuing operations in the Timelock.

### 3. Timelock (`DAOExecutor.sol`)
- **Standard**: OpenZeppelin TimelockController.
- **Role**: The owner of the Treasury. It executes transactions after the mandatory delay has passed.
- **Configuration**:
  - `minDelay` is set to 0 initially, as the *Governor* contract enforces the effective delay before scheduling the batch.
  - **Proposer**: Only the Governor contract.
  - **Executor**: Any address (open execution).

### 4. Treasury (`Treasury.sol`)
- **Role**: Holds the ETH funds of the protocol.
- **Access Control**:
  - `EXECUTOR_ROLE` (Timelock): Can set allocations and release funds.
  - `TOKEN_ROLE` (CVDToken): Can withdraw funds (redemptions).
- **Fund Management**:
  - Funds are logically separated into "Allocations" (budgets) for different categories (OpEx, Experimental, High Conviction).
  - This adds a second layer of safety; even if a proposal passes, it cannot spend more than the allocated budget for that category.

## Governance Flow

1.  **Proposal Creation**: A user calls `proposeTyped` specifying the targets, values, calldata, and `ProposalType`.
2.  **Voting Period**: Users vote. Power is derived from `Sqrt(Balance)`.
3.  **Quorum Check**: The required quorum depends on the `ProposalType` (4%, 10%, or 20% of total quadratic supply).
4.  **Queuing**:
    - If successful, the proposal is queued.
    - The Governor calculates the custom delay (1, 3, or 7 days).
    - The operation is scheduled in the Timelock with this specific delay.
5.  **Execution**: After the delay, anyone can trigger the execution.
6.  **Effect**: The Timelock calls the Treasury to release funds or perform other actions.

## Diagram
```mermaid
graph TD
    User[User]
    subgraph Governance
        Token[CVDToken]
        Gov[CryptoVenturesDAO]
    end
    subgraph Security
        Time[DAOExecutor / Timelock]
    end
    subgraph Assets
        Treasury[Treasury Contract]
    end

    User -- Deposit ETH --> Token
    Token -- Mint CVD --> User
    User -- Delegate/Vote --> Gov
    Token -- 1. getVotes (Sqrt) --> Gov
    User -- ProposeTyped --> Gov
    Gov -- 2. Queue (Custom Delay) --> Time
    Time -- 3. Execute --> Treasury
    Treasury -- 4. Release Funds --> External
```
