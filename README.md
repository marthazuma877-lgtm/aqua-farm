
An innovative blockchain-based platform for on-chain aquaculture financing, enabling investors to participate in fish farming operations through tokenized investments.

## 🌊 Overview

AquaFarm revolutionizes aquaculture financing by creating a transparent, decentralized platform where fish farms can register their operations and receive investments through tokenized participation. Investors can purchase farm tokens representing ownership stakes in specific aquaculture operations and receive proportional returns from harvest profits.

## 🏗️ System Architecture

The AquaFarm platform consists of two main smart contracts:

### 1. Farm Registry Contract (`farm-registry.clar`)
- **Farm Registration**: Allows aquaculture operators to register their fish farms
- **Farm Management**: Handles farm details, status updates, and operational data
- **Ownership Tracking**: Maintains farm ownership and operator permissions
- **Validation**: Ensures farm data integrity and compliance

### 2. Investment Pool Contract (`investment-pool.clar`)
- **Investment Management**: Processes investor contributions to registered farms
- **Token Distribution**: Issues farm-specific investment tokens to contributors
- **Profit Distribution**: Handles harvest revenue sharing among token holders
- **Liquidity Management**: Tracks investment pools and token balances

## 🚀 Key Features

### For Farm Operators
- **Easy Registration**: Simple process to register fish farming operations
- **Transparent Operations**: Public visibility of farm metrics and performance
- **Direct Funding**: Access to investment capital without traditional banking
- **Automated Payouts**: Smart contract-based profit distribution to investors

### For Investors
- **Tokenized Participation**: Purchase tokens representing farm ownership stakes
- **Diversified Portfolio**: Invest across multiple fish farming operations
- **Transparent Returns**: Clear visibility into farm performance and profits
- **Liquid Investment**: Tradeable tokens representing farm investments

## 🔧 Technical Implementation

### Farm Registry Features
- Farm registration with detailed metadata
- Operator verification and permissions
- Farm status management (active, harvesting, closed)
- Investment capacity and funding goals
- Harvest tracking and reporting

### Investment Pool Features
- Multi-farm investment pools
- Proportional token distribution
- Automated profit sharing calculations
- Investment limits and validation
- Token balance tracking

## 💰 Economic Model

1. **Farm Registration**: Operators register their aquaculture operations with detailed information
2. **Investment Phase**: Investors contribute STX to specific farm pools in exchange for farm tokens
3. **Operations Phase**: Farms operate with funded capital, updating status periodically
4. **Harvest Phase**: Farm revenues are distributed proportionally to token holders
5. **Reinvestment**: Profits can be withdrawn or reinvested into additional farm operations

## 🛡️ Security Features

- **Owner-only Operations**: Critical functions restricted to contract deployers and farm operators
- **Input Validation**: Comprehensive checks on all user inputs and parameters
- **Safe Math Operations**: Protection against overflow and underflow conditions
- **State Management**: Proper handling of contract states and transitions

## 📊 Data Structures

### Farm Data
- Farm ID and registration details
- Operator principal and contact information
- Farm location and operational metrics
- Investment capacity and current funding
- Harvest history and performance data

### Investment Data
- Investor principal and investment amounts
- Token balances and ownership percentages
- Investment timestamps and pool assignments
- Profit distribution records

## 🔄 Workflow

1. **Registration**: Fish farm operators register their operations with the platform
2. **Investment**: Investors browse registered farms and contribute funding
3. **Tokenization**: Investment contributions are converted to farm-specific tokens
4. **Operations**: Farms operate using pooled investment capital
5. **Harvesting**: Farm revenues are recorded and distributed to token holders
6. **Reinvestment**: The cycle continues with new farming operations and investments

## 🧪 Testing

The project includes comprehensive test suites for both contracts:
- Unit tests for individual contract functions
- Integration tests for cross-contract interactions
- Edge case testing for error conditions
- Performance testing for large-scale operations

## 🚀 Getting Started

1. **Install Clarinet**: Follow the Clarinet installation guide
2. **Clone Project**: Download the AquaFarm project files
3. **Run Tests**: Execute `clarinet test` to verify contract functionality
4. **Deploy Locally**: Use `clarinet console` for local testing and development
5. **Deploy to Testnet**: Configure and deploy to Stacks testnet for broader testing

## 📋 Contract Functions

### Farm Registry
- `register-farm`: Register a new fish farming operation
- `update-farm-status`: Update farm operational status
- `get-farm-info`: Retrieve farm registration details
- `verify-farm-operator`: Validate farm operator permissions

### Investment Pool
- `invest-in-farm`: Make an investment in a specific farm
- `distribute-profits`: Distribute harvest profits to token holders
- `get-investment-balance`: Check investor token balances
- `withdraw-investment`: Process investment withdrawals

## 🤝 Contributing

We welcome contributions to the AquaFarm platform! Please review our contribution guidelines and submit pull requests for improvements, bug fixes, or new features.

## 📄 License

This project is released under the MIT License. See the LICENSE file for detailed terms and conditions.

## 🔗 Links

- [Clarinet Documentation](https://docs.hiro.so/clarinet)
- [Clarity Language Reference](https://docs.stacks.co/clarity)
- [Stacks Blockchain](https://www.stacks.co)

---

**AquaFarm** - Democratizing aquaculture financing through blockchain technology 🐟🌊