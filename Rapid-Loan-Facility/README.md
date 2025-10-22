# Decentralized Flash Loan Protocol

A Clarity smart contract implementing a decentralized flash loan protocol on the Stacks blockchain. The protocol enables instant, uncollateralized loans that must be repaid within the same transaction, with automated fee distribution to liquidity providers.

## Overview

This flash loan protocol allows borrowers to take out loans without collateral, provided they repay the loan plus fees within the same blockchain transaction. Liquidity providers can deposit STX tokens into the pool and earn fees from flash loan operations through a share-based reward distribution system.

## Key Features

- Instant, uncollateralized loans with same-transaction repayment requirement
- Automated fee distribution between protocol and liquidity providers
- Share-based liquidity provider reward system
- Comprehensive borrower and loan analytics tracking
- Reentrancy protection for secure loan execution
- Protocol pause functionality for emergency situations
- Maximum loan limits to protect pool liquidity
- Daily volume tracking and historical loan data

## Protocol Parameters

- Flash Loan Fee: 0.05% (5 basis points)
- Provider Fee Share: 80%
- Protocol Fee Share: 20%
- Maximum Loan Per Transaction: 50% of available pool liquidity

## Core Functions

### For Liquidity Providers

#### deposit-liquidity
Deposits STX tokens into the liquidity pool and receives proportional shares.

Parameters:
- deposit-amount (uint): Amount of STX to deposit

Returns: (ok true) on success

#### withdraw-liquidity
Withdraws liquidity by burning shares and receiving proportional STX amount.

Parameters:
- shares-to-withdraw (uint): Number of shares to burn for withdrawal

Returns: (ok amount-withdrawn) with the STX amount withdrawn

#### claim-provider-rewards
Claims accumulated fee rewards earned from flash loan operations.

Parameters: None

Returns: (ok reward-amount) with the amount of STX claimed

### For Borrowers

#### execute-flash-loan
Executes a flash loan that must be repaid within the same transaction.

Parameters:
- loan-amount (uint): Amount of STX to borrow
- borrower-address (principal): Address receiving the loan
- callback-contract-address (principal): Contract to execute with borrowed funds

Returns: (ok true) on successful execution and repayment

#### repay-loan
Repays a flash loan with the required fee.

Parameters:
- original-loan-amount (uint): The original borrowed amount

Returns: (ok true) on successful repayment

### For Protocol Owner

#### toggle-protocol-pause
Pauses or unpauses the protocol for emergency situations.

Parameters:
- should-pause (bool): True to pause, false to unpause

Returns: (ok true) on success

Access: Contract owner only

#### withdraw-protocol-fees
Withdraws accumulated protocol fees.

Parameters:
- withdrawal-amount (uint): Amount of fees to withdraw

Returns: (ok true) on success

Access: Contract owner only

#### emergency-withdraw
Emergency function to withdraw funds from the contract.

Parameters:
- withdrawal-amount (uint): Amount to withdraw

Returns: (ok true) on success

Access: Contract owner only

## Read-Only Functions

### Pool Information

- get-pool-total-liquidity: Returns total liquidity in the pool
- get-contract-stx-balance: Returns current STX balance of the contract
- get-accumulated-fees: Returns accumulated protocol fees
- get-max-loan-amount: Returns maximum allowed loan amount
- is-paused: Returns whether protocol is paused
- get-protocol-stats: Returns comprehensive protocol statistics

### Provider Information

- get-provider-deposit-amount: Returns a provider's total deposits
- get-provider-share-balance: Returns a provider's share balance
- get-unclaimed-rewards: Returns unclaimed rewards for a provider
- get-total-rewards-earned: Returns total rewards earned by a provider
- calculate-provider-reward-share: Calculates a provider's share of available rewards

### Borrower Information

- get-borrower-loan-count: Returns number of loans taken by a borrower
- get-borrower-total-volume: Returns total volume borrowed by a borrower
- get-borrower-analytics: Returns comprehensive borrower statistics

### Loan Information

- calculate-loan-fee: Calculates the fee for a given loan amount
- get-loan-details: Returns details of a specific loan by ID
- get-total-loans-executed: Returns total number of loans executed
- get-total-volume-borrowed: Returns total volume borrowed across all loans
- get-daily-volume: Returns loan volume for a specific day

## Security Features

### Reentrancy Protection
The protocol implements a reentrancy guard through the is-flash-loan-active flag, preventing recursive calls during loan execution.

### Loan Limits
Maximum loan amount is capped at 50% of available pool liquidity to ensure sufficient reserves.

### Pause Mechanism
Contract owner can pause the protocol in emergency situations, preventing new deposits and loan executions.

### Access Control
Critical administrative functions are restricted to the contract owner.

## Error Codes

- ERR-UNAUTHORIZED-ACCESS (100): Caller not authorized for this operation
- ERR-INSUFFICIENT-POOL-LIQUIDITY (101): Pool lacks sufficient liquidity
- ERR-LOAN-REPAYMENT-FAILED (102): Loan was not repaid correctly
- ERR-INVALID-LOAN-AMOUNT (103): Invalid loan amount specified
- ERR-CALLBACK-EXECUTION-FAILED (104): Callback contract execution failed
- ERR-REENTRANCY-GUARD-ACTIVE (105): Reentrancy attack prevented
- ERR-INSUFFICIENT-SHARE-BALANCE (106): Insufficient shares for withdrawal
- ERR-PROTOCOL-PAUSED (107): Protocol is currently paused
- ERR-SHARE-MINT-CALCULATION-FAILED (108): Share minting calculation error
- ERR-INSUFFICIENT-FEE-BALANCE (109): Insufficient fee balance
- ERR-TOKEN-TRANSFER-FAILED (110): Token transfer operation failed
- ERR-NO-CLAIMABLE-REWARDS (111): No rewards available to claim
- ERR-INVALID-TIME-PERIOD (112): Invalid time period specified
- ERR-LOAN-LIMIT-EXCEEDED (113): Loan amount exceeds maximum limit

## Fee Distribution

When a flash loan is executed, the 0.05% fee is split as follows:

- 80% to liquidity providers (distributed proportionally by share ownership)
- 20% to protocol (accumulated for contract owner withdrawal)

## Share Calculation

Liquidity provider shares are calculated using the formula:

- First deposit: shares = deposit-amount
- Subsequent deposits: shares = (deposit-amount * total-shares) / contract-balance

This ensures fair distribution based on the pool's current value.

## Use Cases

Flash loans enable various DeFi strategies:

- Arbitrage opportunities across different exchanges
- Collateral swap operations
- Liquidation of undercollateralized positions
- Refinancing positions to better rates
- Complex multi-step DeFi transactions

## Technical Requirements

- Blockchain: Stacks
- Language: Clarity
- Token: STX (native Stacks token)

## Analytics and Tracking

The protocol maintains comprehensive analytics:

- Per-borrower loan count and volume statistics
- Daily loan volume tracking
- Historical loan execution records
- Provider reward history
- Protocol-wide statistics (total loans, volume, fees)

## Deployment Considerations

Before deploying this contract:

1. Verify the contract owner address is correctly set
2. Review and adjust fee percentages if needed
3. Consider initial liquidity requirements
4. Test all functions thoroughly on testnet
5. Audit the contract for security vulnerabilities
6. Ensure proper callback contract implementation for borrowers

## Limitations

- Flash loans must be repaid in the same transaction
- Maximum loan size is 50% of available pool liquidity
- Contract relies on proper implementation of borrower callback contracts
- No built-in price oracle for multi-asset scenarios