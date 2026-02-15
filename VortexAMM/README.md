# VortexAMM

A decentralized exchange protocol built on the Stacks blockchain, secured by Bitcoin finality. VortexAMM implements a constant-product automated market maker (AMM) for trustless token swaps.

## Overview

VortexAMM enables users to:
- Open exchange lanes for any token pair
- Provide liquidity and earn trading fees
- Execute token swaps with slippage protection
- Exit lanes and claim proportional shares

## Features

### Exchange Lanes
- **Permissionless Creation**: Anyone can open a new lane for any token pair
- **Constant Product Formula**: Uses the x*y=k pricing model for predictable swap rates
- **0.3% Trading Fee**: Accrues to liquidity providers

### Liquidity Management
- **Join Lane**: Supply token pairs to earn VRTX tokens
- **Exit Lane**: Burn VRTX tokens to withdraw proportional assets
- **Slippage Protection**: Minimum output parameters prevent unfavorable trades

### Swap Functions
- **Bidirectional Swaps**: Trade coin-one for coin-two or vice versa
- **Estimate System**: Estimate swap outputs before execution
- **MEV Protection**: Slippage limits guard against front-running

## Architecture

### State Variables
- `lane-index`: Tracks total number of lanes created

### Data Maps
- `vortex-lanes`: Stores lane metadata and coin weights
- `vrtx-balances`: Tracks VRTX token balances per participant
- `lane-directory`: Maps token pairs to lane IDs

### Key Functions

#### Read-Only
- `get-lane`: Retrieve lane data by ID
- `get-vrtx-balance`: Check VRTX token balance for a participant
- `find-lane`: Look up lane ID by token pair
- `get-output-amount`: Calculate swap output with fees applied
- `estimate-swap`: Estimate swap result before execution

#### Public
- `open-lane`: Initialise a new exchange lane with seed amounts
- `join-lane`: Deposit assets and mint VRTX tokens
- `exit-lane`: Burn VRTX tokens and withdraw assets
- `swap-one-for-two`: Execute coin-one to coin-two swap
- `swap-two-for-one`: Execute coin-two to coin-one swap

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u300 | err-unauthorized | Caller lacks required permissions |
| u301 | err-paused | Contract operations are paused |
| u302 | err-insufficient-liquidity | Lane lacks sufficient weight |
| u303 | err-invalid-value | Invalid calculation result |
| u304 | err-slippage-exceeded | Output below minimum threshold |
| u305 | err-zero-amount | Zero amount provided |
| u306 | err-lane-exists | Lane already exists for token pair |
| u307 | err-lane-not-found | Lane does not exist |
| u308 | err-insufficient-balance | Insufficient VRTX token balance |

## Usage Examples

### Opening a Lane
```clarity
(contract-call? .vortexamm open-lane
  'SP2..coin-one
  'SP2..coin-two
  u1000000
  u1000000)
```

### Joining a Lane
```clarity
(contract-call? .vortexamm join-lane
  u0        ;; lane-id
  u500000   ;; amount-one
  u500000   ;; amount-two
  u1000)    ;; min-vrtx
```

### Swapping Tokens
```clarity
(contract-call? .vortexamm swap-one-for-two
  u0        ;; lane-id
  u10000    ;; amount-in
  u9500)    ;; min-out
```

### Exiting a Lane
```clarity
(contract-call? .vortexamm exit-lane
  u0       ;; lane-id
  u5000    ;; vrtx-burned
  u4900    ;; min-one
  u4900)   ;; min-two
```

## Security Considerations

- Always use minimum output parameters to guard against slippage
- Verify lane data before executing large trades
- Large swaps may experience significant price impact
- Liquidity providers may be exposed to impermanent loss

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Security**: Bitcoin-anchored
- **Fee**: 0.3% per swap to liquidity providers
- **Pricing Model**: Constant product (x*y=k)
- **LP Token**: VRTX

## Development

### Prerequisites
- Clarinet CLI
- Stacks wallet
- Node.js (for testing)

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy
```