
## Overview

ProofShip is a Clarity smart contract that provides immutable, timestamped proof of delivery events on the Stacks blockchain. It enables logistics companies, courier services, and supply chain participants to record and verify shipment milestones with cryptographic certainty.

## Features

- **Shipment Registration**: Create unique shipment records with sender, recipient, and tracking details
- **Event Timestamping**: Record delivery milestones (picked up, in transit, delivered, etc.) with block height timestamps
- **Multi-Party Verification**: Support for carrier, sender, and recipient confirmations
- **Dispute Resolution**: Built-in flagging and resolution system for disputed shipments
- **Metadata Storage**: Attach custom data to shipments (location, temperature, photos, etc.)
- **Access Control**: Role-based permissions for carriers, senders, and recipients
- **Audit Trail**: Complete immutable history of all shipment events

## Contract Functions

### Public Functions

- `register-shipment`: Create a new shipment record
- `add-event`: Add a timestamped event to a shipment
- `update-status`: Update shipment status
- `confirm-delivery`: Recipient confirms delivery
- `dispute-shipment`: Flag shipment for dispute
- `resolve-dispute`: Admin resolves disputed shipment
- `add-metadata`: Attach additional data to shipment
- `transfer-carrier`: Transfer shipment to new carrier

### Read-Only Functions

- `get-shipment`: Retrieve shipment details
- `get-event`: Get specific event details
- `get-shipment-events`: List all events for a shipment
- `get-metadata`: Retrieve shipment metadata
- `is-carrier`: Check if address is registered carrier
- `get-shipment-count`: Get total shipments by sender

## Use Cases

1. **Last-Mile Delivery**: Courier services proving package delivery
2. **Cold Chain Logistics**: Temperature-sensitive shipment tracking
3. **International Shipping**: Multi-leg journey proof points
4. **High-Value Goods**: Secure custody chain for valuables
5. **Legal Documents**: Proof of service for important papers

## Getting Started

### Prerequisites

- Clarinet CLI installed
- Basic understanding of Clarity smart contracts

### Installation

```bash
clarinet new proofship
cd proofship
```

### Testing

```bash
clarinet check
clarinet test
```

## Project Structure

```
proofship/
├── contracts/
│   └── proofship.clar
├── tests/
├── settings/
├── docs/
├── Clarinet.toml
├── package.json
└── README.md
```

## Security Considerations

- Only authorized carriers can add events
- Shipment data is immutable once written
- Dispute resolution requires admin privileges
- All actions are timestamped with block height

## License

MIT
