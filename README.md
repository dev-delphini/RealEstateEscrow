# RealEstateEscrow

A multi-signature wallet smart contract for real estate transactions built on the Stacks blockchain using Clarity. This contract manages property transactions requiring consensus from three parties: buyer, seller, and escrow agent.

## Overview

RealEstateEscrow provides a secure, trustless escrow mechanism for real estate transactions. The contract holds funds in escrow until all three parties (buyer, seller, and escrow agent) sign off on the transaction, ensuring that property transfers occur only when all parties agree.

## Features

- **Multi-Signature Authorization**: Requires signatures from buyer, seller, and escrow agent before releasing funds
- **Secure Fund Management**: Holds STX tokens in escrow until transaction completion
- **Transaction Lifecycle Management**: Tracks escrow status through creation, signing, and completion
- **Cancellation Support**: Allows escrow cancellation with unanimous consent from all parties
- **Automatic Execution**: Automatically transfers funds to seller when all signatures are collected
- **Signature Tracking**: Monitors individual party signatures in real-time
- **Validation Controls**: Enforces business rules to prevent invalid transactions
- **Property Identification**: Links escrow to specific property IDs

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity (Version 3)
- **Token Standard**: STX (native Stacks token)
- **Epoch**: Latest
- **Contract Name**: RealEstateEscrow

### Architecture

The contract implements a state machine with the following states:
- `pending`: Escrow created, awaiting signatures
- `completed`: All parties signed, funds transferred to seller
- `cancelled`: All parties agreed to cancel, funds refunded to buyer

### Data Structures

**Escrow Record**:
```clarity
{
    buyer: principal,
    seller: principal,
    escrow-agent: principal,
    amount: uint,
    property-id: (string-ascii 100),
    buyer-signed: bool,
    seller-signed: bool,
    agent-signed: bool,
    status: (string-ascii 20),
    created-at: uint
}
```

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller is not authorized to perform this action |
| u101 | ERR-ESCROW-NOT-FOUND | Escrow ID does not exist |
| u102 | ERR-ALREADY-SIGNED | Party has already signed this escrow |
| u103 | ERR-ESCROW-ALREADY-COMPLETED | Escrow has already been completed |
| u104 | ERR-ESCROW-ALREADY-CANCELLED | Escrow has already been cancelled |
| u105 | ERR-INSUFFICIENT-FUNDS | Insufficient funds for transaction |
| u106 | ERR-TRANSFER-FAILED | STX transfer failed |
| u107 | ERR-INVALID-AMOUNT | Amount must be greater than zero |
| u108 | ERR-INVALID-PARTY | Invalid party configuration (duplicate addresses) |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development tool
- Node.js (v16 or higher)
- npm or yarn

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd RealEstateEscrow
```

2. Install dependencies:
```bash
cd RealEstateEscrow_contract
npm install
```

3. Verify installation:
```bash
clarinet --version
```

## Usage Examples

### Creating an Escrow

```clarity
(contract-call? .RealEstateEscrow create-escrow
    'ST1BUYER-ADDRESS
    'ST2SELLER-ADDRESS
    'ST3AGENT-ADDRESS
    u1000000  ;; Amount in microSTX (1 STX = 1,000,000 microSTX)
    "PROPERTY-ID-12345"
)
;; Returns: (ok u0)  ;; Escrow ID
```

### Signing as Buyer

```clarity
(contract-call? .RealEstateEscrow buyer-sign u0)
;; Returns: (ok true)
```

### Signing as Seller

```clarity
(contract-call? .RealEstateEscrow seller-sign u0)
;; Returns: (ok true)
```

### Signing as Escrow Agent

```clarity
(contract-call? .RealEstateEscrow agent-sign u0)
;; Returns: (ok true)
;; Note: When the third party signs, funds are automatically transferred to the seller
```

### Querying Escrow Details

```clarity
(contract-call? .RealEstateEscrow get-escrow u0)
;; Returns: (some { buyer: ..., seller: ..., ... })
```

### Checking Signature Status

```clarity
(contract-call? .RealEstateEscrow get-signature-status u0)
;; Returns: (ok { buyer-signed: true, seller-signed: true, agent-signed: false })
```

### Checking if Fully Signed

```clarity
(contract-call? .RealEstateEscrow is-fully-signed u0)
;; Returns: (ok true) or (ok false)
```

### Cancelling an Escrow

```clarity
;; All three parties must sign before calling cancel
(contract-call? .RealEstateEscrow buyer-sign u0)
(contract-call? .RealEstateEscrow seller-sign u0)
(contract-call? .RealEstateEscrow agent-sign u0)

;; Then any party can trigger the cancellation
(contract-call? .RealEstateEscrow cancel-escrow u0)
;; Returns: (ok true)
;; Funds are refunded to the buyer
```

## Contract Functions Documentation

### Public Functions

#### `create-escrow`
Creates a new escrow transaction.

**Parameters**:
- `buyer` (principal): Address of the property buyer
- `seller` (principal): Address of the property seller
- `escrow-agent` (principal): Address of the neutral escrow agent
- `amount` (uint): Amount of STX to hold in escrow (in microSTX)
- `property-id` (string-ascii 100): Unique identifier for the property

**Returns**: `(ok uint)` - The escrow ID

**Validations**:
- Amount must be greater than zero
- All three parties must have different addresses
- Buyer must have sufficient STX balance
- Funds are transferred from buyer to contract upon creation

#### `buyer-sign`
Records buyer's signature approval for the escrow.

**Parameters**:
- `escrow-id` (uint): The ID of the escrow to sign

**Returns**: `(ok true)`

**Validations**:
- Caller must be the buyer
- Escrow must be in "pending" status
- Buyer cannot sign twice

**Auto-execution**: If this is the final signature needed, funds are automatically transferred to the seller.

#### `seller-sign`
Records seller's signature approval for the escrow.

**Parameters**:
- `escrow-id` (uint): The ID of the escrow to sign

**Returns**: `(ok true)`

**Validations**:
- Caller must be the seller
- Escrow must be in "pending" status
- Seller cannot sign twice

**Auto-execution**: If this is the final signature needed, funds are automatically transferred to the seller.

#### `agent-sign`
Records escrow agent's signature approval for the escrow.

**Parameters**:
- `escrow-id` (uint): The ID of the escrow to sign

**Returns**: `(ok true)`

**Validations**:
- Caller must be the escrow agent
- Escrow must be in "pending" status
- Agent cannot sign twice

**Auto-execution**: If this is the final signature needed, funds are automatically transferred to the seller.

#### `cancel-escrow`
Cancels the escrow and refunds the buyer. Requires all three parties to have signed.

**Parameters**:
- `escrow-id` (uint): The ID of the escrow to cancel

**Returns**: `(ok true)`

**Validations**:
- Caller must be one of the three parties
- Escrow must be in "pending" status
- All three parties must have already signed
- Funds are refunded to the buyer

### Read-Only Functions

#### `get-escrow`
Retrieves complete escrow details.

**Parameters**:
- `escrow-id` (uint): The ID of the escrow

**Returns**: `(optional { ... })` - Escrow data or none if not found

#### `get-escrow-nonce`
Returns the current escrow counter (next escrow ID).

**Returns**: `(ok uint)` - The next escrow ID that will be assigned

#### `is-fully-signed`
Checks if all three parties have signed the escrow.

**Parameters**:
- `escrow-id` (uint): The ID of the escrow

**Returns**: `(ok bool)` - True if all parties signed, false otherwise

#### `get-signature-status`
Retrieves the signature status for each party.

**Parameters**:
- `escrow-id` (uint): The ID of the escrow

**Returns**: `(ok { buyer-signed: bool, seller-signed: bool, agent-signed: bool })`

## Testing

Run the test suite:

```bash
npm test
```

Run tests with coverage and cost analysis:

```bash
npm run test:report
```

Run tests in watch mode:

```bash
npm run test:watch
```

## Deployment Guide

### Local Deployment (Clarinet)

1. Start the Clarinet console:
```bash
clarinet console
```

2. The contract is automatically deployed in the local environment.

3. Interact with the contract using the console.

### Testnet Deployment

1. Configure your deployment settings in `Clarinet.toml`

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

3. Note the deployed contract address for interaction.

### Mainnet Deployment

**WARNING**: Ensure thorough testing and security audits before mainnet deployment.

1. Configure mainnet deployment settings

2. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

3. Verify the contract on a Stacks explorer

## Security Considerations

### Best Practices

1. **Fund Safety**: Funds are held by the contract and can only be released to the seller (on completion) or refunded to the buyer (on cancellation)

2. **Authorization**: Each function validates that the caller is authorized to perform the requested action

3. **State Management**: The contract prevents double-signing and enforces proper state transitions

4. **Automatic Execution**: Once all signatures are collected, fund transfer happens automatically to prevent coordination issues

5. **Validation**: The contract validates all inputs including:
   - Non-zero amounts
   - Unique party addresses
   - Sufficient balances
   - Valid escrow states

### Known Limitations

1. **No Partial Signatures for Cancellation**: Cancellation requires all three parties to sign, which may cause issues if one party becomes unresponsive

2. **No Timeouts**: The contract does not implement automatic timeout mechanisms. Escrows can remain pending indefinitely

3. **No Fee Distribution**: The contract does not handle escrow agent fees. Fee arrangements must be handled outside the contract

4. **Fixed Party Structure**: The three-party structure cannot be modified after escrow creation

5. **No Dispute Resolution**: The contract does not provide built-in dispute resolution mechanisms

### Recommendations

- **Use Reputable Escrow Agents**: Choose experienced and trusted escrow agents
- **Verify Addresses**: Double-check all principal addresses before creating escrows
- **Monitor Transactions**: Keep track of signature status and escrow state
- **Consider Time Constraints**: Establish off-chain agreements for response timeframes
- **Audit Before Production**: Conduct thorough security audits before handling real transactions
- **Test Thoroughly**: Use testnet extensively before mainnet deployment

## Transaction Flow

1. **Initialization**: Buyer creates escrow with `create-escrow`, transferring funds to the contract
2. **Review Period**: All three parties review the escrow details
3. **Signing Phase**: Each party signs using their respective sign function
4. **Automatic Execution**: When the third signature is received, the contract automatically:
   - Transfers funds to the seller (for completion), or
   - Refunds funds to the buyer (for cancellation)
5. **Completion**: Escrow status is updated to "completed" or "cancelled"

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## License

ISC

## Support

For issues, questions, or contributions, please open an issue in the repository.

## Version History

- **v1.0.0** - Initial release
  - Multi-signature escrow functionality
  - Buyer, seller, and agent signing
  - Automatic fund transfer on completion
  - Escrow cancellation with refunds
  - Comprehensive validation and error handling
