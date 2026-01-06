
A decentralized price protection mechanism built on Stacks blockchain that automatically releases financial support to agricultural producers when commodity prices fall below predetermined safety thresholds.

## Overview

This smart contract establishes an autonomous stabilization fund that monitors commodity prices and distributes compensation to registered farmers when market conditions deteriorate. The system maintains price floors for various agricultural products, protecting farmers from volatile market swings.

## Core Functionality

### Fund Management
- Contract owner deposits STX tokens into the stabilization pool
- Pool balance tracked and managed transparently on-chain
- Withdrawal controls ensure fund security and proper governance

### Farmer Registration
- Agricultural producers register with their principal address
- Each farmer can register multiple crop types they produce
- Registration creates an on-chain record of eligible participants

### Price Threshold Configuration
- Owner sets minimum viable price points for each commodity
- Thresholds represent the floor below which farmers receive support
- Flexible configuration allows adjustment to market realities

### Price Updates and Fund Distribution
- Authorized price oracle updates current market prices
- Contract automatically compares current prices against thresholds
- When prices drop below floor, eligible farmers receive proportional compensation
- Distribution amount calculated based on price deficit and available funds

### Claim Processing
- Farmers submit claims when prices fall below thresholds
- Contract validates eligibility and calculates compensation
- Automatic transfer of STX from stabilization pool to farmer
- Claims tracked to prevent duplicate payments for same price event

## Key Features

- **Autonomous Operation**: No manual intervention needed once configured
- **Transparent Pricing**: All price data and thresholds recorded on-chain
- **Fair Distribution**: Proportional compensation based on actual price drops
- **Fraud Prevention**: Registration and claim validation prevent abuse
- **Multi-Commodity Support**: Track and support various agricultural products
- **Emergency Controls**: Owner can pause distributions during anomalies

## Contract Functions

### Administrative
- `initialize-pool`: Owner funds the stabilization pool
- `set-price-threshold`: Configure minimum viable prices per crop
- `update-oracle`: Change authorized price data provider
- `withdraw-funds`: Owner emergency withdrawal capability
- `toggle-active-status`: Pause or resume contract operations

### Farmer Operations
- `register-farmer`: Add new agricultural producer to system
- `register-crop`: Associate crop types with farmer account
- `submit-claim`: Request compensation when prices drop
- `check-eligibility`: Query if farmer qualifies for support

### Price Management
- `update-current-price`: Oracle posts latest market prices
- `get-price-status`: Compare current price vs threshold
- `calculate-compensation`: Determine support amount for price drop

## Data Structures

### Farmer Records
- Principal address
- Registration timestamp
- Crop types produced
- Active status
- Total claims submitted
- Total compensation received

### Price Data
- Crop identifier
- Current market price
- Minimum threshold price
- Last update timestamp
- Price deficit percentage

### Claim Records
- Farmer principal
- Crop type
- Claim timestamp
- Price at claim time
- Compensation amount
- Disbursement status

## Security Considerations

- Only contract owner can fund pool and set thresholds
- Single authorized oracle prevents price manipulation
- Claim validation ensures farmers registered before price drop
- Sufficient balance checks prevent overdraft
- Emergency pause mechanism for critical situations

## Usage Example

1. Contract owner deposits 1,000,000 STX into stabilization pool
2. Owner sets wheat price threshold at 5.50 per bushel
3. Farmers register their principals and declare wheat production
4. Oracle updates wheat price to 4.75 per bushel (below threshold)
5. Eligible wheat farmers submit claims
6. Contract calculates compensation based on 0.75 deficit
7. STX automatically transferred to qualifying farmers
8. Claims recorded to prevent duplicate payments

## Technical Requirements

- Stacks blockchain 2.1+
- Clarity language version 2
- Minimum pool funding recommended: 500,000 STX
- Oracle update frequency: Daily or per market session

## Development

Built with Clarinet development framework for Clarity smart contracts.

### Commands
```bash
clarinet check          # Validate contract syntax
clarinet test          # Run test suite
clarinet console       # Interactive contract testing
```

## License

MIT License - Open source agricultural support infrastructure
