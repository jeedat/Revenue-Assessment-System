# Revenue Assessment System Smart Contract

## Overview

The Revenue Assessment System is a comprehensive Clarity smart contract designed for automated calculation and management of fiscal obligations using a progressive tier-based assessment model. Built on the Stacks blockchain, this contract enables transparent, immutable tracking of earnings, obligations, and remittances.

## Features

### Core Functionality
- **Progressive Assessment Tiers**: Five-tier graduated system with rates from 10% to 35%
- **Automated Calculations**: Real-time obligation computation based on total earnings
- **Payment Tracking**: Complete history of all remittances with timestamps
- **Multi-Role Authorization**: Flexible permission system for administrators and assessors
- **Emergency Controls**: System-wide pause mechanism for security

### Assessment Tiers

| Tier | Earnings Range | Rate |
|------|---------------|------|
| 1 | $0 - $50,000 | 10% |
| 2 | $50,001 - $100,000 | 15% |
| 3 | $100,001 - $250,000 | 22% |
| 4 | $250,001 - $500,000 | 28% |
| 5 | $500,001+ | 35% |

## Contract Architecture

### Data Structures

**Revenue Payers Map**
```clarity
{
  total-earnings: uint,
  obligation-amount: uint,
  amount-remitted: uint,
  last-assessed: uint,
  assessment-percentage: uint,
  is-registered: bool
}
```

**Assessment Tiers Map**
```clarity
{
  min-earnings: uint,
  max-earnings: uint,
  rate: uint
}
```

**Remittance Records Map**
```clarity
{
  amount: uint,
  timestamp: uint,
  status: string-ascii
}
```

## Public Functions

### Administrative Functions

#### `register-payer (payer principal)`
Registers a new revenue payer in the system.
- **Authorization**: Authorized assessors only
- **Returns**: `(ok bool)`

#### `authorize-assessor (assessor principal)`
Grants assessment permissions to a principal.
- **Authorization**: System administrator only
- **Returns**: `(ok bool)`

#### `update-assessment-tier (tier-id uint) (min-earnings uint) (max-earnings uint) (rate uint)`
Modifies tier parameters.
- **Authorization**: System administrator only
- **Constraints**: Rate ≤ 50%, min < max earnings
- **Returns**: `(ok bool)`

#### `set-payer-percentage (payer principal) (rate uint)`
Sets custom assessment rate for specific payer.
- **Authorization**: System administrator only
- **Constraints**: Rate ≤ 50%
- **Returns**: `(ok bool)`

#### `deactivate-payer (payer principal)`
Deactivates a registered payer.
- **Authorization**: System administrator only
- **Returns**: `(ok bool)`

#### `toggle-system-status ()`
Enables or disables the entire contract system.
- **Authorization**: System administrator only
- **Returns**: `(ok bool)`

### Operational Functions

#### `add-earnings (payer principal) (amount uint)`
Records additional earnings for a payer.
- **Authorization**: Authorized assessors only
- **Constraints**: Amount > 0, payer must be registered
- **Returns**: `(ok bool)`

#### `calculate-obligation (payer principal)`
Computes total obligation based on current earnings.
- **Authorization**: Authorized assessors only
- **Effect**: Updates obligation amount and assessment timestamp
- **Returns**: `(ok uint)` - calculated obligation amount

#### `remit-obligation (amount uint)`
Processes payment from the transaction sender.
- **Authorization**: Any registered payer (for self)
- **Constraints**: Amount > 0, amount ≤ outstanding obligation
- **Effect**: Updates remittance records and total collected
- **Returns**: `(ok uint)` - remitted amount

## Read-Only Functions

#### `get-payer-info (payer principal)`
Retrieves complete payer record.
- **Returns**: `(optional payer-record)`

#### `get-assessment-tier (tier-id uint)`
Returns tier configuration.
- **Returns**: `(optional tier-record)`

#### `get-remittance-history (payer principal) (period uint)`
Fetches payment history for specific period.
- **Returns**: `(optional remittance-record)`

#### `get-system-stats ()`
Returns contract statistics.
- **Returns**: 
  ```clarity
  {
    total-collected: uint,
    default-rate: uint,
    assessment-period: uint,
    is-active: bool
  }
  ```

#### `preview-obligation-calculation (earnings uint)`
Calculates obligation without storing (dry run).
- **Returns**: `uint` - calculated obligation

#### `get-outstanding-obligation (payer principal)`
Returns remaining unpaid obligation.
- **Returns**: `(optional uint)`

#### `get-system-administrator ()`
Returns the administrator principal.
- **Returns**: `principal`

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR_NOT_AUTHORIZED | Caller lacks required permissions |
| u101 | ERR_INVALID_VALUE | Invalid amount or numeric value |
| u102 | ERR_INVALID_PERCENTAGE | Assessment rate exceeds maximum (50%) |
| u103 | ERR_PAYER_NOT_REGISTERED | Payer not found in system |
| u104 | ERR_INSUFFICIENT_FUNDS | Insufficient balance (reserved) |
| u105 | ERR_PAYMENT_COMPLETE | Payment already processed (reserved) |
| u106 | ERR_INVALID_CYCLE | Invalid assessment period (reserved) |
| u107 | ERR_INVALID_ADDRESS | Invalid principal address |

## Usage Examples

### Registering a New Payer
```clarity
(contract-call? .revenue-assessment-system register-payer 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Adding Earnings
```clarity
(contract-call? .revenue-assessment-system add-earnings 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 
  u75000)
```

### Calculating Obligation
```clarity
(contract-call? .revenue-assessment-system calculate-obligation 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Remitting Payment
```clarity
(contract-call? .revenue-assessment-system remit-obligation u5000)
```

### Previewing Calculation
```clarity
(contract-call? .revenue-assessment-system preview-obligation-calculation u150000)
;; Returns: u19000 (10% of 50K + 15% of 50K + 22% of 50K)
```

## Security Considerations

1. **Access Control**: Three-tier permission system (Administrator, Assessors, Payers)
2. **Input Validation**: All inputs validated for type, range, and existence
3. **Emergency Shutdown**: System can be paused by administrator
4. **Immutable Records**: All remittances permanently recorded on-chain
5. **Principal Validation**: Prevents operations on invalid addresses

## Deployment

1. Deploy contract to Stacks blockchain
2. Contract deployer automatically becomes system administrator
3. Administrator authorizes initial assessors
4. Begin registering payers and processing operations

