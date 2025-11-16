
## Overview

TrustCare is a decentralized reputation and verification system for remote healthcare providers built on the Stacks blockchain using Clarity smart contracts. The system enables patients to rate and review telehealth providers while maintaining transparency, immutability, and trust in the remote care ecosystem.

## Features

### Core Functionality

- **Provider Registration**: Healthcare providers can register with their credentials and specialty
- **Patient Reviews**: Patients can submit ratings and reviews for providers they've consulted
- **Reputation Scoring**: Automatic calculation of provider reputation based on reviews
- **Verification System**: Track verified consultations and provider credentials
- **Review Management**: View, filter, and manage reviews with anti-spam protection
- **Statistics Tracking**: Comprehensive tracking of provider performance metrics
- **Dispute Resolution**: Flag and manage disputed reviews for quality control

### Key Features

1. **Immutable Records**: All reviews and ratings are permanently stored on the blockchain
2. **Anti-Spam Protection**: Users can only review each provider once
3. **Weighted Reputation**: Reputation scores factor in number of reviews and recency
4. **Provider Profiles**: Detailed provider information including specialties and verification status
5. **Consultation Tracking**: Record and verify completed telehealth sessions
6. **Review Statistics**: Track helpful votes and review quality metrics

## Smart Contract Structure

### Data Maps

- `providers`: Store provider profiles and credentials
- `reviews`: Individual patient reviews with ratings and comments
- `consultations`: Record of verified telehealth sessions
- `user-reviews`: Track which users have reviewed which providers
- `provider-stats`: Aggregate statistics for each provider

### Public Functions

- `register-provider`: Register as a telehealth provider
- `update-provider-info`: Update provider profile information
- `submit-review`: Submit a rating and review for a provider
- `record-consultation`: Record a completed telehealth session
- `flag-review`: Flag inappropriate or disputed reviews
- `mark-review-helpful`: Vote on review helpfulness
- `update-verification-status`: Update provider verification

### Read-Only Functions

- `get-provider`: Retrieve provider profile
- `get-review`: Get specific review details
- `get-provider-stats`: Get provider statistics
- `calculate-reputation-score`: Calculate current reputation score
- `has-reviewed`: Check if user has reviewed a provider
- `get-provider-review-count`: Get total reviews for provider

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm

### Installation

```bash
cd trustcare
npm install
```

### Testing

Run syntax check:
```bash
clarinet check
```

Run tests:
```bash
clarinet test
```

## Usage Example

### Register as a Provider

```clarity
(contract-call? .trustcare register-provider 
  "Dr. Jane Smith" 
  "Cardiology" 
  "MD, Board Certified Cardiologist")
```

### Submit a Review

```clarity
(contract-call? .trustcare submit-review 
  'ST1PROVIDER... 
  u9 
  "Excellent consultation, very thorough and professional")
```

### Check Provider Reputation

```clarity
(contract-call? .trustcare calculate-reputation-score 'ST1PROVIDER...)
```

## Contract Constants

- Minimum rating: 1
- Maximum rating: 10
- Initial reputation score: 500
- Review character limits: 10-1000 characters

## Error Codes

- `err-owner-only (u100)`: Unauthorized access
- `err-not-found (u101)`: Resource not found
- `err-already-exists (u102)`: Duplicate entry
- `err-invalid-rating (u103)`: Rating out of range
- `err-invalid-input (u104)`: Invalid input parameters
- `err-already-reviewed (u105)`: Duplicate review
- `err-unauthorized (u106)`: Unauthorized action

## Security Considerations

- Only contract owner can update verification status
- Users cannot review the same provider multiple times
- All data is immutable once written
- Provider profiles can only be updated by the provider themselves

## Future Enhancements

- Integration with decentralized identity systems
- Token-based rewards for quality reviews
- Advanced analytics and reporting
- Multi-signature verification for provider credentials
- Dispute resolution mechanisms

## License

MIT License

## Support

For issues and questions, please open an issue in the repository.
