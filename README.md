A decentralized autonomous organization (DAO) for collective vehicle insurance coverage. Fleet Insurance DAO enables vehicle owners to pool resources together, share insurance costs, and collectively manage claims through on-chain governance.

## Overview

Fleet Insurance DAO is a smart contract-based insurance pool where members can:
- Join the pool by registering their vehicles and paying premiums
- Contribute to a shared insurance fund
- File claims for vehicle damages or losses
- Vote on claim approvals through decentralized governance
- Withdraw approved claim amounts
- Earn rewards for participating in governance

## Core Features

### 1. **Member Management**
- Register as a DAO member with vehicle details
- Update vehicle information
- Track member status and contribution history

### 2. **Premium System**
- Flexible premium payment structure
- Monthly premium contributions
- Premium calculation based on vehicle type and coverage level
- Penalty system for late payments

### 3. **Claims Processing**
- Submit claims with detailed information
- Multi-stage claim workflow (Pending → Approved/Rejected → Paid)
- Evidence submission and documentation
- Claim amount validation

### 4. **Governance & Voting**
- One member, one vote system
- Vote on claim approvals
- Voting period with deadlines
- Quorum requirements for valid decisions
- Voting rewards for active participation

### 5. **Treasury Management**
- Shared insurance fund pool
- Transparent fund tracking
- Premium collection and claim payouts
- Fund utilization reporting

### 6. **Risk Assessment**
- Member risk scoring
- Claims history tracking
- Premium adjustment based on claim frequency
- Coverage level management

## Technical Specifications

### Contract Functions

**Public Functions:**
- `register-member` - Register new member with vehicle
- `pay-premium` - Pay monthly insurance premium
- `file-claim` - Submit insurance claim
- `vote-on-claim` - Cast vote on pending claim
- `withdraw-claim` - Withdraw approved claim amount
- `update-vehicle-info` - Update registered vehicle details

**Read-Only Functions:**
- `get-member-info` - Retrieve member details
- `get-vehicle-info` - Get vehicle information
- `get-claim-details` - View claim information
- `get-pool-balance` - Check total pool balance
- `get-member-voting-power` - Check voting eligibility
- `calculate-premium` - Calculate required premium amount

**Admin Functions:**
- `set-premium-rate` - Adjust base premium rates
- `process-claim-result` - Finalize claim after voting
- `update-pool-parameters` - Modify pool settings

## Data Structures

### Member Profile
- Principal address
- Registration timestamp
- Premium payment status
- Total contributions
- Claims filed
- Risk score
- Active status

### Vehicle Record
- Vehicle ID
- Owner principal
- Vehicle type (sedan, suv, truck, etc.)
- Registration number
- Coverage level
- Valuation

### Claim Record
- Claim ID
- Claimant principal
- Amount requested
- Description and evidence
- Claim status
- Vote count (approval/rejection)
- Submission and resolution timestamps

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd fleet-dao

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Deployment

```bash
# Deploy to testnet
clarinet integrate

# Deploy to mainnet
clarinet deploy --mainnet
```

## Usage Examples

### Register as Member
```clarity
(contract-call? .fleet-insurance-dao register-member 
  "VH123456" 
  u1 ;; sedan
  u100000000 ;; valuation in micro-STX
  u2 ;; coverage level
)
```

### Pay Premium
```clarity
(contract-call? .fleet-insurance-dao pay-premium u5000000)
```

### File Claim
```clarity
(contract-call? .fleet-insurance-dao file-claim 
  u50000000 
  "Accident damage to front bumper - police report #45678"
)
```

### Vote on Claim
```clarity
(contract-call? .fleet-insurance-dao vote-on-claim u1 true)
```

## Security Considerations

- Only registered members can file claims
- Voting restricted to active premium-paying members
- Claims cannot exceed member's coverage limit
- Multi-signature requirements for large withdrawals
- Time-locked claim processing
- Fraud prevention through voting consensus

## Governance Rules

- Minimum 60% approval required for claim acceptance
- Voting period: 7 days (10080 blocks)
- Members must be current on premiums to vote
- Governance rewards distributed after participation

## Future Enhancements

- Multi-vehicle coverage per member
- Tiered premium discounts for claim-free periods
- Reinsurance pool integration
- Cross-chain oracle integration for accident verification
- NFT-based membership certificates
- Automated premium reminders

## Contributing

Contributions are welcome! Please read our contributing guidelines before submitting PRs.

## License

MIT License

## Contact & Support

For questions and support, please open an issue in the repository.

---

**Built with Clarity on Stacks Blockchain**
