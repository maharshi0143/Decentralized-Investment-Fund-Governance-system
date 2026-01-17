# Gas Usage Report

Generated from `hardhat-gas-reporter`.

## Methods

| Contract | Method | Min | Max | Avg | Calls |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **CryptoVenturesDAO** | `castVote` | - | - | 84,188 | 1 |
| | `execute` | - | - | 118,802 | 1 |
| | `proposeTyped` | - | - | 121,654 | 2 |
| | `queue` | - | - | 144,271 | 1 |
| **CVDToken** | `delegate` | 95,611 | 95,623 | 95,620 | 4 |
| | `deposit` | 99,375 | 130,890 | 123,011 | 4 |
| **DAOExecutor** | `grantRole` | 51,268 | 51,508 | 51,388 | 6 |
| **Treasury** | `grantRole` | - | - | 51,529 | 6 |

## Deployments

| Contract | Gas Used | % of Limit |
| :--- | :--- | :--- |
| **CryptoVenturesDAO** | 3,946,573 | 6.6 % |
| **CVDToken** | 1,928,180 | 3.2 % |
| **DAOExecutor** | 1,538,754 | 2.6 % |
| **Treasury** | 727,051 | 1.2 % |

## Analysis
- **Governance**: Creating a proposal (~121k gas) and queuing (~144k gas) are the most expensive operations, which is expected due to the storage of proposal data and Timelock interactions.
- **Token**: `deposit` (~123k gas) is relatively high because it involves an external CALL to the Treasury (forwarding ETH) and minting tokens (updating checkpoints). `delegate` (~95k) is standard for checkpointed voting tokens.
- **Optimization**:
    - The `deposit` function could be optimized by using `Assembly` for the ETH transfer, though `call` is safer and cleaner.
    - `proposeTyped` uses `super.propose` which manages the core logic; the overhead for typed config is minimal (one storage slot `SSTORE`).
