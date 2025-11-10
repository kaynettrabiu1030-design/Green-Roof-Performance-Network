# Green Roof Performance Network

Living roof monitoring with thermal performance tracking and biodiversity assessment.

## Overview

The Green Roof Performance Network is a blockchain-based system designed to monitor, manage, and incentivize green roof installations in urban environments. By combining IoT sensor data with smart contracts, this platform tracks thermal performance, manages maintenance schedules, rewards biodiversity conservation, and enables trading of cooling credits for verified urban heat island mitigation.

## System Architecture

This project consists of five interconnected smart contracts that work together to create a comprehensive green roof management ecosystem:

### 1. Roof Asset Registry
Maps and catalogs green roofs with detailed specifications including:
- Geographic location and installation area
- Substrate depth and composition
- Plant species inventory
- Drainage system specifications
- Installation date and ownership records

### 2. Thermal Performance Oracle
Calculates and tracks the cooling benefits provided by green roofs:
- Temperature differential monitoring via sensor data
- Energy savings calculations
- Cooling degree-day reductions
- Building energy performance improvements
- Historical performance analytics

### 3. Irrigation Maintenance Scheduler
Automated maintenance management system that:
- Monitors soil moisture levels in real-time
- Triggers irrigation alerts based on moisture thresholds
- Schedules plant replacement when health indicators decline
- Tracks maintenance history and costs
- Optimizes water usage efficiency

### 4. Cooling Credit Marketplace
A trading platform for verified cooling benefits:
- Issues credits based on verified thermal performance
- Enables buying and selling of cooling credits
- Tracks credit ownership and transfer history
- Provides price discovery mechanisms
- Validates energy savings claims

### 5. Biodiversity Survey Bounties
Incentivizes ecological monitoring and conservation:
- Rewards documentation of pollinator visits
- Tracks species diversity metrics
- Bounties for ecological survey submissions
- Community science engagement
- Biodiversity scoring system

## Use Cases

- **Building Owners**: Track ROI on green roof investments through quantified energy savings
- **Urban Planners**: Monitor aggregate cooling benefits across city infrastructure
- **Environmental Organizations**: Document and reward biodiversity conservation efforts
- **Maintenance Companies**: Access automated scheduling and performance tracking
- **Researchers**: Analyze large-scale data on green roof performance metrics

## Benefits

- **Urban Heat Island Mitigation**: Quantifiable reduction in local temperatures
- **Energy Efficiency**: Reduced cooling costs for buildings
- **Biodiversity Conservation**: Habitat creation in urban environments
- **Stormwater Management**: Reduced runoff and improved water quality
- **Carbon Sequestration**: Plant growth captures atmospheric CO2
- **Economic Incentives**: Tradable credits create financial value

## Technical Stack

- **Blockchain**: Stacks (Bitcoin L2)
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Data Standards**: IoT sensor integration ready

## Getting Started

### Prerequisites

- Clarinet installed ([Installation Guide](https://docs.hiro.so/clarinet))
- Node.js and npm
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/kaynettrabiu1030-design/Green-Roof-Performance-Network.git

# Navigate to project directory
cd Green-Roof-Performance-Network

# Install dependencies
npm install

# Check contract syntax
clarinet check
```

### Running Tests

```bash
# Run all contract tests
npm test

# Run specific contract tests
clarinet test tests/roof-asset-registry_test.ts
```

## Contract Deployment

Contracts can be deployed to Stacks testnet or mainnet:

```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet check`
5. Submit a pull request

## License

MIT License - see LICENSE file for details

## Contact

For questions or collaboration opportunities, please open an issue on GitHub.

## Acknowledgments

This project supports sustainable urban development and climate change mitigation through decentralized technology and community engagement.

---

**Building greener cities, one roof at a time.**
