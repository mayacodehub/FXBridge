# FXBridge

A decentralized synthetic assets protocol on the Stacks blockchain that enables users to create synthetic exposure to traditional forex currency pairs without directly holding the underlying assets.

## Overview

FXBridge allows users to mint synthetic tokens representing major currency pairs (EUR/USD, GBP/JPY) using STX as collateral. The protocol maintains price feeds through authorized oracles and ensures positions are properly collateralized at a 150% ratio.

## Features

- **Synthetic Currency Pairs**: Support for EUR/USD and GBP/JPY synthetic tokens
- **Collateralized Positions**: 150% over-collateralization using STX tokens
- **Oracle Price Feeds**: Real-time price updates with validity checks
- **SIP-010 Compliance**: Full SIP-010 fungible token standard implementation
- **Position Management**: Mint, burn, and transfer synthetic tokens
- **Collateral Management**: Deposit and withdraw STX collateral safely

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Token Standard**: SIP-010 Fungible Token
- **Collateral Ratio**: 150%
- **Price Validity**: 1 hour (3600 seconds)
- **Token Decimals**: 8
- **Supported Pairs**: 
  - EUR/USD (synEURUSD)
  - GBP/JPY (synGBPJPY)

## Architecture

### Core Components

1. **Fungible Tokens**: Two synthetic tokens (`syn-eurusd`, `syn-gbpjpy`)
2. **Price Feeds**: Oracle-maintained price data with timestamps
3. **Collateral System**: STX-based collateral management
4. **Position Tracking**: User positions with locked collateral amounts

### Key Constants

```clarity
COLLATERAL-RATIO: 150% (u150)
PRICE-VALIDITY: 3600 seconds
TOKEN-DECIMALS: 8
PRECISION: 100000000 (10^8)
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0+
- Node.js v18+
- TypeScript

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd FXBridge
```

2. Navigate to the contract directory:
```bash
cd FXBridge_contract
```

3. Install dependencies:
```bash
npm install
```

4. Check contract syntax:
```bash
clarinet check
```

5. Run tests:
```bash
npm test
```

## Usage Examples

### Basic Operations

#### 1. Deposit Collateral
```clarity
;; Deposit 1000 STX as collateral
(contract-call? .FXBridge deposit-collateral u1000000000)
```

#### 2. Update Price (Oracle Only)
```clarity
;; Update EUR/USD price to 1.10 (with 8 decimals)
(contract-call? .FXBridge update-price "EURUSD" u110000000)
```

#### 3. Mint Synthetic Tokens
```clarity
;; Mint 100 synEURUSD tokens
(contract-call? .FXBridge mint-synthetic "EURUSD" u10000000000)
```

#### 4. Burn Synthetic Tokens
```clarity
;; Burn 50 synEURUSD tokens
(contract-call? .FXBridge burn-synthetic "EURUSD" u5000000000)
```

#### 5. Transfer Synthetic Tokens
```clarity
;; Transfer 25 synEURUSD tokens to another user
(contract-call? .FXBridge transfer-synthetic "EURUSD" u2500000000 tx-sender 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 none)
```

### Query Functions

#### Check Price Data
```clarity
;; Get current EUR/USD price
(contract-call? .FXBridge get-price "EURUSD")
```

#### Check User Balances
```clarity
;; Get user's STX collateral balance
(contract-call? .FXBridge get-user-collateral 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get user's synthetic token balance
(contract-call? .FXBridge get-synthetic-balance 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 "EURUSD")
```

## Contract Functions Documentation

### Administrative Functions

#### `set-contract-owner(new-owner: principal)`
- **Access**: Contract owner only
- **Purpose**: Transfer contract ownership
- **Returns**: `(response bool uint)`

#### `set-oracle-authorized(new-oracle: principal)`
- **Access**: Contract owner only  
- **Purpose**: Set authorized oracle for price updates
- **Returns**: `(response bool uint)`

### Oracle Functions

#### `update-price(pair: string-ascii, price: uint)`
- **Access**: Authorized oracle only
- **Purpose**: Update price feed for currency pair
- **Parameters**: 
  - `pair`: Currency pair ("EURUSD" or "GBPJPY")
  - `price`: Price with 8 decimal precision
- **Returns**: `(response bool uint)`

### User Functions

#### `deposit-collateral(amount: uint)`
- **Purpose**: Deposit STX as collateral
- **Parameters**: `amount` - STX amount in microSTX
- **Returns**: `(response uint uint)`

#### `withdraw-collateral(amount: uint)`
- **Purpose**: Withdraw STX collateral (must maintain minimum ratio)
- **Parameters**: `amount` - STX amount in microSTX
- **Returns**: `(response uint uint)`

#### `mint-synthetic(pair: string-ascii, amount: uint)`
- **Purpose**: Mint synthetic tokens using collateral
- **Requirements**: Sufficient collateral, valid price data
- **Returns**: `(response uint uint)`

#### `burn-synthetic(pair: string-ascii, amount: uint)`
- **Purpose**: Burn synthetic tokens and release collateral
- **Returns**: `(response uint uint)`

### Read-Only Functions

#### `get-price(pair: string-ascii)`
- **Returns**: Price data including timestamp and updated-by

#### `get-user-collateral(user: principal)`
- **Returns**: User's STX collateral balance

#### `get-user-position(user: principal, pair: string-ascii)`
- **Returns**: User's position data for currency pair

#### `get-required-collateral(pair: string-ascii, synthetic-amount: uint)`
- **Returns**: Required STX collateral for given synthetic amount

#### `is-price-valid(pair: string-ascii)`
- **Returns**: Boolean indicating if price data is still valid

## Deployment Guide

### Local Deployment (Devnet)

1. Start local Clarinet console:
```bash
clarinet console
```

2. Deploy contract:
```clarity
::deploy_contract FXBridge
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## Security Considerations

### Collateralization
- **Over-collateralization**: 150% ratio protects against price volatility
- **Collateral checks**: All operations verify sufficient collateral
- **Price staleness**: Prices expire after 1 hour to prevent stale data usage

### Access Control
- **Owner functions**: Critical functions restricted to contract owner
- **Oracle authorization**: Only authorized oracle can update prices
- **User isolation**: Users can only manage their own positions

### Price Feed Security
- **Timestamp validation**: Prevents replay attacks with old prices
- **Single oracle**: Consider multi-oracle setup for production
- **Price bounds**: Consider implementing price deviation limits

### Potential Risks
1. **Oracle dependency**: Single point of failure for price feeds
2. **STX volatility**: Collateral value fluctuations affect positions
3. **Liquidation**: No automated liquidation mechanism implemented
4. **Price manipulation**: Single oracle could be compromised

### Recommendations
- Implement multi-oracle price feeds
- Add automated liquidation mechanism
- Consider price deviation limits
- Implement emergency pause functionality
- Add timelock for critical parameter changes

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| 100 | ERR-OWNER-ONLY | Function restricted to contract owner |
| 101 | ERR-NOT-AUTHORIZED | Unauthorized access attempt |
| 102 | ERR-INVALID-AMOUNT | Invalid amount parameter |
| 103 | ERR-INSUFFICIENT-COLLATERAL | Insufficient collateral for operation |
| 104 | ERR-PRICE-TOO-OLD | Price data has expired |
| 105 | ERR-INVALID-PAIR | Unsupported currency pair |
| 106 | ERR-INSUFFICIENT-BALANCE | Insufficient token balance |

## Testing

Run the test suite:

```bash
npm test
```

Check contract with Clarinet:

```bash
clarinet check
```

Analyze contract:

```bash
clarinet analyze
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## License

[Add your license here]

## Support

For questions or support, please [open an issue](link-to-issues) on the repository.