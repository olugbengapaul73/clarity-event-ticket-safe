# Clarity Event Ticket Safe

A fraud-proof event ticketing system built on the Stacks blockchain using Clarity smart contracts.

## Overview

Clarity Event Ticket Safe provides a secure, transparent ticketing platform with built-in anti-scalping measures, dynamic QR token generation, resale controls, and venue-verifiable passes. The system prevents fraud while enabling legitimate secondary market transactions.

## Features

### Core Functionality
- **Secure Ticket Minting**: Create tickets with unique identifiers and seat assignments
- **Dynamic QR Tokens**: Generate time-sensitive, cryptographically secure QR codes for venue entry
- **Anti-Scalping Protection**: Enforce pricing limits and transfer restrictions to prevent ticket scalping
- **Resale Controls**: Set maximum resale prices and limit the number of transfers
- **Venue Verification**: Allow venues to validate tickets in real-time
- **Seat Management**: Track seat assignments and prevent double-booking

### Security Features
- Transfer restrictions to prevent unauthorized resales
- Price ceilings on secondary market transactions
- Maximum transfer limits per ticket
- Scan validation to prevent ticket reuse
- Ownership verification at every step

## Smart Contracts

### ticket-core.clar
The main contract handling all ticketing operations:
- Ticket minting and initialization
- Seat assignment management
- Transfer controls with anti-scalping rules
- Resale price enforcement
- QR token generation for venue validation
- Scan verification and validation

## Technical Specifications

- **Blockchain**: Stacks (Bitcoin-anchored Layer 2)
- **Language**: Clarity
- **Contract Type**: Non-fungible token (NFT) based ticketing system

## Use Cases

- Concert and music festival ticketing
- Sports event admissions
- Theater and performing arts venues
- Conference and convention passes
- Any event requiring fraud-proof admission control

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm (for testing)
- Stacks wallet for deployment

### Installation

```bash
# Clone the repository
git clone https://github.com/olugbengapaul73/clarity-event-ticket-safe.git

# Navigate to project directory
cd clarity-event-ticket-safe

# Install dependencies
npm install

# Run Clarinet checks
clarinet check

# Run tests
npm test
```

## Project Structure

```
clarity-event-ticket-safe/
├── contracts/
│   └── ticket-core.clar       # Main ticketing contract
├── tests/
│   └── ticket-core.test.ts    # Test suite
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml              # Project configuration
└── README.md
```

## License

MIT License

## Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues for bugs and feature requests.
