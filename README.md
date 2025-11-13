# Thermal Comfort Credit Market

## Overview

The Thermal Comfort Credit Market is a blockchain-based system for creating tradable credits based on maintaining healthy indoor environmental conditions. This platform incentivizes property owners and managers to maintain optimal thermal comfort levels by issuing credits for compliance with ASHRAE 55 standards, creating a market mechanism for healthy building practices.

## Problem Statement

Indoor environmental quality directly impacts occupant health, productivity, and well-being. However, maintaining optimal conditions often requires investment that may not have immediate financial returns. Traditional building management lacks mechanisms to:

- Quantify and verify thermal comfort compliance
- Reward sustained healthy indoor conditions
- Enable trading of environmental performance credits
- Ensure non-degradation of indoor air quality standards

## Solution

This smart contract ecosystem creates a decentralized market for thermal comfort credits by:

1. **Oracle-Based Monitoring**: Real-time collection of temperature, humidity, CO2, PM2.5, and VOC data with calibration verification
2. **Standards-Based Scoring**: ASHRAE 55 compliance assessment including adaptive comfort models
3. **Credit Marketplace**: Issuance, trading, and burning of credits with built-in non-degradation clauses

## System Architecture

### Smart Contracts

#### 1. IAQ Oracle (`iaq-oracle.clar`)
The Indoor Air Quality Oracle serves as the data ingestion layer:

- **Environmental Data Streams**: Temperature, humidity, CO2 levels, PM2.5, VOC measurements
- **Calibration Management**: Tracks sensor calibration status and validity periods
- **Data Validation**: Ensures readings fall within acceptable ranges
- **Timestamp Verification**: Prevents stale or future-dated data submissions

**Key Functions:**
- Submit sensor readings with authentication
- Retrieve latest validated measurements
- Manage sensor calibration records
- Query historical data ranges

#### 2. Comfort Index (`comfort-index.clar`)
The Comfort Index contract implements ASHRAE 55 compliance scoring:

- **ASHRAE 55 Calculations**: Implements standard thermal comfort models
- **Adaptive Model Support**: Accounts for occupant adaptation and seasonal variations
- **Compliance Scoring**: Generates quantitative scores based on multiple parameters
- **Performance Tracking**: Maintains historical compliance records

**Key Functions:**
- Calculate comfort scores from IAQ data
- Assess ASHRAE 55 compliance levels
- Generate performance reports
- Track compliance trends over time

#### 3. Credit Market (`credit-market.clar`)
The Credit Market contract manages the economic layer:

- **Credit Issuance**: Mint credits based on verified compliance scores
- **Trading Mechanism**: Enable peer-to-peer credit transfers
- **Burn Functionality**: Retire credits to claim compliance benefits
- **Non-Degradation Enforcement**: Prevent gaming through declining standards

**Key Functions:**
- Issue credits for compliance periods
- Transfer credits between participants
- Burn credits for regulatory compliance
- Enforce minimum performance thresholds
- Track credit supply and circulation

## Technical Specifications

### Technology Stack
- **Blockchain**: Stacks blockchain (Bitcoin-secured)
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Vitest with Clarinet SDK

### Data Standards
- **Temperature**: Celsius (±0.5°C accuracy)
- **Humidity**: Relative humidity percentage (±3% accuracy)
- **CO2**: Parts per million (±50 ppm accuracy)
- **PM2.5**: µg/m³ (±10% accuracy)
- **VOC**: Parts per billion (±15% accuracy)

### Compliance Thresholds (ASHRAE 55)
- **Temperature Range**: 20-26°C (operative temperature)
- **Humidity Range**: 30-70% RH
- **CO2 Levels**: <1000 ppm
- **PM2.5**: <35 µg/m³ (24-hour average)
- **Total VOC**: <500 ppb

## Use Cases

### Building Managers
- Earn credits by maintaining superior indoor conditions
- Monetize environmental performance investments
- Demonstrate compliance with health standards
- Access performance analytics and trends

### Regulatory Bodies
- Verify building compliance through immutable records
- Enforce minimum environmental standards
- Track market-wide improvement trends
- Reduce inspection costs through automation

### Credit Buyers
- Purchase credits to offset non-compliant periods
- Meet regulatory requirements efficiently
- Support healthier building practices
- Trade credits on secondary markets

### Occupants/Tenants
- Verify building environmental claims
- Access transparent air quality records
- Benefit from healthier indoor environments
- Participate in building performance decisions

## Economic Model

### Credit Valuation
Credits represent verified hours of ASHRAE 55 compliance. Market value is determined by:

- **Supply/Demand Dynamics**: Natural market pricing
- **Compliance Requirements**: Regulatory mandates drive demand
- **Seasonal Factors**: Climate impacts compliance difficulty
- **Building Class**: Premium buildings may command higher prices

### Non-Degradation Mechanism
The system prevents strategic degradation through:

- **Baseline Requirements**: Minimum performance floors
- **Trend Analysis**: Detection of systematic decline
- **Penalty Clauses**: Reduced credit issuance for deteriorating conditions
- **Verification Windows**: Multi-day compliance periods

## Getting Started

### Prerequisites
```bash
# Install Clarinet
curl -fsSL https://github.com/hirosystems/clarinet/releases/latest/download/install.sh | sh

# Verify installation
clarinet --version
```

### Installation
```bash
# Clone the repository
git clone https://github.com/ghaliyotibi-ctrl/Thermal-Comfort-Credit-Market.git

# Navigate to project directory
cd Thermal-Comfort-Credit-Market

# Install dependencies
npm install
```

### Running Tests
```bash
# Check contract syntax
clarinet check

# Run test suite
npm test

# Run specific contract tests
clarinet test tests/iaq-oracle_test.ts
clarinet test tests/comfort-index_test.ts
clarinet test tests/credit-market_test.ts
```

### Deployment
```bash
# Deploy to Devnet
clarinet integrate

# Deploy to Testnet (requires configuration)
clarinet deploy --testnet

# Deploy to Mainnet (requires configuration)
clarinet deploy --mainnet
```

## Development Roadmap

### Phase 1: Core Infrastructure ✅
- IAQ Oracle implementation
- Comfort Index calculations
- Credit Market mechanics
- Basic testing suite

### Phase 2: Enhanced Features (Planned)
- Multi-sensor aggregation
- Advanced analytics dashboard
- Automated credit issuance
- Secondary market mechanisms

### Phase 3: Ecosystem Integration (Future)
- IoT sensor integration protocols
- Building management system APIs
- Regulatory reporting tools
- Mobile applications

### Phase 4: Scale & Optimization (Future)
- Cross-chain interoperability
- Layer-2 scaling solutions
- Governance mechanisms
- Decentralized oracle networks

## Security Considerations

- **Oracle Security**: Only authorized sensors can submit data
- **Data Integrity**: Cryptographic verification of measurements
- **Market Manipulation**: Safeguards against wash trading
- **Access Control**: Role-based permissions for critical functions
- **Upgrade Safety**: Immutable core logic with configurable parameters

## Contributing

We welcome contributions! Please see our contributing guidelines:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contact & Support

- **GitHub**: [ghaliyotibi-ctrl](https://github.com/ghaliyotibi-ctrl)
- **Issues**: [GitHub Issues](https://github.com/ghaliyotibi-ctrl/Thermal-Comfort-Credit-Market/issues)
- **Documentation**: [Project Wiki](https://github.com/ghaliyotibi-ctrl/Thermal-Comfort-Credit-Market/wiki)

## Acknowledgments

- ASHRAE for thermal comfort standards
- Stacks Foundation for blockchain infrastructure
- Hiro for Clarinet development tools
- Open-source contributors

---

**Disclaimer**: This system is provided for informational and experimental purposes. Always consult with qualified professionals for building management and regulatory compliance decisions.
