
## Overview

Weatherix is a decentralized agricultural weather insurance system built on Stacks blockchain using Clarity smart contracts. The platform provides automated insurance payouts to farmers based on real-time weather data, protecting them against weather-related crop losses.

## System Architecture

The Weatherix system consists of two main smart contracts:

### 1. Weather Oracle Contract (`weather-oracle.clar`)
- Manages weather data submissions and validation
- Stores regional weather information including rainfall, temperature, and drought conditions
- Provides weather data access for insurance policy evaluation
- Implements basic weather event detection algorithms

### 2. Insurance Pool Contract (`insurance-pool.clar`)
- Manages insurance policy creation and premium payments
- Handles automated payout calculations based on weather triggers
- Maintains insurance pool funding and reserves
- Processes farmer claims and payouts

## Key Features

### Core Functionality
- **Policy Creation**: Farmers can create insurance policies by specifying crop type, location, coverage amount, and trigger conditions
- **Premium Payment**: Secure premium payment system with automatic policy activation
- **Weather Data Integration**: Real-time weather data processing and storage
- **Automated Payouts**: Smart contract-based automatic payouts when trigger conditions are met
- **Pool Management**: Transparent insurance pool funding and reserve management

### Weather Triggers
- **Drought Protection**: Automatic payouts during extended dry periods
- **Excessive Rainfall**: Coverage for flood and waterlogging damage
- **Temperature Extremes**: Protection against frost and heat wave damage
- **Seasonal Patterns**: Multi-parameter weather pattern analysis

### Security Features
- **Multi-signature validation** for weather data submissions
- **Time-locked payouts** to prevent fraud
- **Reserve fund management** to ensure solvency
- **Policy validation** to prevent duplicate or invalid claims

## Smart Contract Architecture

### Weather Oracle Contract
```clarity
;; Core data structures for weather tracking
;; Regional weather data storage
;; Weather event detection functions
;; Data validation and submission controls
```

### Insurance Pool Contract
```clarity
;; Policy management and lifecycle
;; Premium calculation and collection
;; Payout trigger evaluation
;; Pool funding and reserve management
```

## Usage Flow

1. **Oracle Setup**: Weather data providers register and begin submitting regional weather data
2. **Pool Funding**: Insurance providers fund the insurance pool with STX tokens
3. **Policy Creation**: Farmers create policies specifying coverage details and trigger conditions
4. **Premium Payment**: Farmers pay premiums to activate their insurance policies
5. **Weather Monitoring**: Oracle continuously monitors weather conditions against policy triggers
6. **Automatic Payouts**: When trigger conditions are met, payouts are automatically processed
7. **Pool Rebalancing**: Insurance pool is maintained through reserves and new funding

## Technical Specifications

### Supported Regions
- North American agricultural zones
- Configurable regional weather parameters
- Expandable to additional geographic regions

### Weather Parameters
- **Rainfall**: Daily, weekly, and monthly precipitation tracking
- **Temperature**: Daily min/max temperature monitoring
- **Drought Index**: Calculated drought severity levels
- **Growing Season**: Crop-specific seasonal weather patterns

### Policy Types
- **Crop Insurance**: Basic crop loss protection
- **Revenue Insurance**: Income protection against weather impacts
- **Parametric Insurance**: Trigger-based automatic payouts
- **Multi-Peril Coverage**: Combined weather risk protection

## Development Setup

### Prerequisites
- Clarinet CLI installed
- Stacks blockchain development environment
- Node.js and npm for testing

### Installation
```bash
cd Weatherix
clarinet check
clarinet test
```

### Testing
The project includes comprehensive test suites for both contracts:
- Unit tests for individual contract functions
- Integration tests for cross-contract interactions
- Scenario tests for real-world weather events

## Contract Deployment

### Testnet Deployment
```bash
clarinet deploy --testnet
```

### Mainnet Deployment
```bash
clarinet deploy --mainnet
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Implement changes with tests
4. Run `clarinet check` to validate syntax
5. Submit pull request with detailed description

## License

MIT License - see LICENSE file for details

## Security Considerations

- All weather data submissions require validation
- Insurance payouts include time delays for dispute resolution
- Pool reserves are maintained at minimum 150% of outstanding liabilities
- Multi-signature requirements for large payouts

## Roadmap

- **Phase 1**: Core weather oracle and basic insurance policies
- **Phase 2**: Advanced weather modeling and prediction algorithms
- **Phase 3**: Integration with satellite weather data providers
- **Phase 4**: Multi-chain deployment and cross-chain weather oracles

## Support

For questions, issues, or contributions, please contact the development team or create an issue in the repository.