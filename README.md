# Patent Licensing Smart Contract

A comprehensive Clarity smart contract for managing patent registration, licensing agreements, royalty payments, and dispute resolution on the Stacks blockchain.

## Overview

This smart contract enables patent holders to register their intellectual property, grant licenses to third parties, collect royalty payments automatically, and manage disputes in a transparent, decentralized manner.

## Features

### 1. Patent Management
- **Register Patents**: Store patent details including hash, title, description, and validity period
- **Transfer Ownership**: Transfer patent rights to another principal
- **Deactivate Patents**: Mark patents as inactive
- **Expiry Tracking**: Automatic validation of patent expiration dates

### 2. License Management
- **Create Licenses**: Issue exclusive or non-exclusive licenses with custom terms
- **Revoke Licenses**: License owners can revoke active licenses
- **Extend Duration**: Extend license validity period
- **Automatic Validation**: Built-in checks for license status and expiration

### 3. Royalty System
- **Custom Rates**: Set royalty rates per license (in basis points, e.g., 500 = 5%)
- **Automatic Calculation**: Calculate royalties based on usage amount
- **Payment Tracking**: Complete history of all royalty payments
- **Platform Fee**: Configurable platform fee (default 5%, max 20%)

### 4. Dispute Resolution
- **File Disputes**: Users can file disputes against patents with detailed reasons
- **Status Tracking**: Monitor dispute status (pending, resolved, etc.)
- **Timestamp Records**: All disputes include filing timestamps

## Key Functions

### Public Functions

#### `register-patent`
```clarity
(register-patent (patent-hash (buff 32)) (title (string-ascii 100)) 
                 (description (string-ascii 500)) (validity-period uint) 
                 (base-royalty-rate uint))
```
Register a new patent with validation period and base royalty rate.

#### `create-license`
```clarity
(create-license (patent-id uint) (licensee principal) (duration uint) 
                (royalty-rate uint) (exclusive bool))
```
Create a license agreement for a registered patent.

#### `pay-royalty`
```clarity
(pay-royalty (license-id uint) (amount uint) (period (string-ascii 20)))
```
Pay royalties for a license. Automatically transfers STX to patent owner.

#### `transfer-patent`
```clarity
(transfer-patent (patent-id uint) (new-owner principal))
```
Transfer patent ownership to a new principal.

#### `revoke-license`
```clarity
(revoke-license (license-id uint))
```
Revoke an active license (licensor only).

#### `file-dispute`
```clarity
(file-dispute (patent-id uint) (reason (string-ascii 300)))
```
File a dispute against a patent with detailed reasoning.

#### `extend-license`
```clarity
(extend-license (license-id uint) (additional-blocks uint))
```
Extend the duration of an existing license.

### Read-Only Functions

#### `get-patent`
```clarity
(get-patent (patent-id uint))
```
Retrieve patent details by ID.

#### `get-license`
```clarity
(get-license (license-id uint))
```
Retrieve license details by ID.

#### `is-license-valid`
```clarity
(is-license-valid (license-id uint))
```
Check if a license is currently valid and active.

#### `get-patent-earnings`
```clarity
(get-patent-earnings (patent-id uint) (owner principal))
```
Get total earnings for a patent owner.

#### `calculate-royalty`
```clarity
(calculate-royalty (amount uint) (rate uint))
```
Calculate royalty amount based on usage and rate.

## Data Structures

### Patent
- `owner`: Principal who owns the patent
- `patent-hash`: 32-byte hash of patent document
- `title`: Patent title (max 100 characters)
- `description`: Patent description (max 500 characters)
- `registration-date`: Block height when registered
- `expiry-date`: Block height when patent expires
- `is-active`: Boolean status
- `base-royalty-rate`: Default royalty rate in basis points

### License
- `patent-id`: Associated patent ID
- `licensee`: Principal who holds the license
- `licensor`: Principal who granted the license
- `start-date`: License start block height
- `end-date`: License expiration block height
- `royalty-rate`: Custom royalty rate in basis points
- `total-paid`: Cumulative royalty payments
- `is-active`: Boolean status
- `exclusive`: Whether license is exclusive

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | `err-owner-only` | Action restricted to contract owner |
| u101 | `err-not-found` | Patent or license not found |
| u102 | `err-unauthorized` | Caller not authorized for action |
| u103 | `err-already-exists` | Resource already exists |
| u104 | `err-invalid-amount` | Invalid amount or rate provided |
| u105 | `err-expired` | Patent or license has expired |
| u106 | `err-not-active` | Resource is not active |
| u107 | `err-insufficient-funds` | Insufficient funds for transaction |
| u108 | `err-invalid-status` | Invalid status for operation |
| u109 | `err-invalid-input` | Invalid input validation failed |

## Security Features

- **Input Validation**: All user inputs are validated before processing
- **Authorization Checks**: Functions verify caller permissions
- **Expiry Validation**: Automatic checks for expired patents/licenses
- **Rate Limits**: Royalty rates capped at 100% (10000 basis points)
- **Buffer Validation**: Ensures patent hashes are exactly 32 bytes
- **String Validation**: Non-empty string requirements for all text fields
- **Self-Action Prevention**: Cannot license to self or transfer patent to self

## Usage Example

```clarity
;; 1. Register a patent
(contract-call? .patent-license register-patent 
  0x1234... ;; patent hash
  "Quantum Computing Algorithm"
  "A revolutionary algorithm for quantum computing optimization"
  u52560 ;; ~1 year validity (assuming 10-min blocks)
  u500) ;; 5% base royalty rate

;; 2. Create a license
(contract-call? .patent-license create-license
  u1 ;; patent-id
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM ;; licensee
  u26280 ;; ~6 months duration
  u300 ;; 3% royalty rate
  false) ;; non-exclusive

;; 3. Pay royalty
(contract-call? .patent-license pay-royalty
  u1 ;; license-id
  u1000000 ;; usage amount in microSTX
  "Q1-2025") ;; payment period
```

## Platform Configuration

- **Default Platform Fee**: 5%
- **Maximum Platform Fee**: 20%
- **Fee Adjustment**: Only contract owner can modify platform fee

## Best Practices

1. **Hash Storage**: Store IPFS or SHA-256 hashes of patent documents
2. **Royalty Rates**: Use basis points (100 = 1%, 10000 = 100%)
3. **Duration Planning**: Consider block production time (~10 minutes on Stacks)
4. **Regular Payments**: Licensees should pay royalties regularly to maintain good standing
5. **Dispute Documentation**: Provide detailed reasons when filing disputes

## Limitations

- Maximum title length: 100 ASCII characters
- Maximum description length: 500 ASCII characters
- Maximum dispute reason: 300 ASCII characters
- Patent hash must be exactly 32 bytes
- Royalty rates cannot exceed 100% (10000 basis points)

