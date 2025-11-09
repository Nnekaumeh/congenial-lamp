# Decentralized Artisan Guild Smart Contract

## Overview

The Decentralized Artisan Guild Smart Contract is a comprehensive blockchain-based system designed to manage collaborative crafting guilds. It enables artisans to pool resources, create and fund crafting ventures, track contributions, distribute earnings based on investment ratios, and participate in democratic guild governance through motions and voting.

## Features

### Core Functionality

- **Artisan Management**: Enroll and manage guild members with skill-based participation
- **Crafting Ventures**: Create, fund, and manage collaborative projects
- **Investment Tracking**: Record and monitor individual artisan contributions
- **Earnings Distribution**: Proportional profit sharing based on investment
- **Democratic Governance**: Motion-based decision making with weighted voting
- **Treasury Management**: Centralized fund tracking and management

## Contract Constants

### System Configuration

- **Guild Master**: Contract deployer with administrative privileges
- **Minimum Guild Artisans**: 3 members required for guild operations
- **Maximum Individual Stake**: 40% cap on individual artisan stake percentage
- **Deliberation Period**: 1,008 blocks for motion voting
- **Maximum Venture Duration**: 52,560 blocks
- **Maximum Uint Value**: 340282366920938463463374607431768211455

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u1 | ERR-UNAUTHORIZED-ACCESS | Caller lacks required permissions |
| u2 | ERR-ARTISAN-NOT-FOUND | Artisan profile does not exist |
| u3 | ERR-ARTISAN-ALREADY-EXISTS | Artisan already enrolled |
| u4 | ERR-INSUFFICIENT-FUNDS | Insufficient balance for operation |
| u5 | ERR-INVALID-AMOUNT | Invalid monetary amount |
| u6 | ERR-VENTURE-NOT-FOUND | Venture does not exist |
| u7 | ERR-VENTURE-ALREADY-EXISTS | Venture ID already in use |
| u8 | ERR-VENTURE-NOT-ACTIVE | Venture not in active state |
| u9 | ERR-INVALID-SHARE-PERCENTAGE | Share exceeds maximum threshold |
| u10 | ERR-WITHDRAWAL-NOT-ALLOWED | Withdrawal not permitted |
| u11 | ERR-VOTING-PERIOD-ENDED | Motion voting period closed |
| u12 | ERR-ALREADY-VOTED | Artisan already cast vote |
| u13 | ERR-MINIMUM-ARTISANS-NOT-MET | Below minimum artisan threshold |
| u14 | ERR-INVALID-INPUT | Invalid input parameter |
| u15 | ERR-INVALID-STRING-LENGTH | String length constraint violation |

## Data Structures

### Artisan Profiles

Stores individual artisan information and activity status.

```clarity
{
  skill-points: uint,
  total-invested-amount: uint,
  apprenticeship-start-date: uint,
  artisan-active-status: bool
}
```

### Crafting Ventures

Manages crafting project details and funding progress.

```clarity
{
  venture-name: (string-ascii 50),
  venture-blueprint: (string-ascii 200),
  required-capital-amount: uint,
  collected-capital-amount: uint,
  projected-profit-amount: uint,
  venture-current-phase: (string-ascii 20),
  venture-initialization-date: uint,
  venture-completion-target-date: uint,
  venture-master-craftsman: principal
}
```

### Venture Earnings Tracking

Tracks accumulated earnings and distribution history.

```clarity
{
  accumulated-total-earnings: uint,
  amount-already-disbursed: uint,
  most-recent-disbursement-date: uint
}
```

### Guild Motions

Manages governance proposals and voting outcomes.

```clarity
{
  motion-proposer: principal,
  motion-subject-title: (string-ascii 100),
  motion-detailed-rationale: (string-ascii 300),
  motion-category-type: (string-ascii 30),
  target-artisan-principal: (optional principal),
  motion-monetary-amount: (optional uint),
  accumulated-supporting-votes: uint,
  accumulated-opposing-votes: uint,
  motion-voting-deadline-block: uint,
  motion-execution-status: bool
}
```

## Public Functions

### Artisan Management

#### enroll-artisan-in-guild

Enrolls a new artisan in the guild with initial skill points.

**Parameters:**
- `new-artisan-principal` (principal): Address of the new artisan
- `initial-skill-points` (uint): Starting skill point allocation

**Returns:** `(response bool uint)`

**Validations:**
- Artisan must not already exist
- Individual stake cannot exceed 40%
- Skill points must be greater than 0

#### deactivate-artisan-from-guild

Deactivates an artisan's participation (Guild Master only).

**Parameters:**
- `artisan-to-deactivate` (principal): Address of artisan to deactivate

**Returns:** `(response bool uint)`

**Validations:**
- Caller must be guild master
- Artisan must be currently active
- Guild must maintain minimum artisan count

### Venture Management

#### initiate-new-crafting-venture

Creates a new crafting venture with funding requirements.

**Parameters:**
- `venture-name-input` (string-ascii 50): Venture name (1-50 characters)
- `venture-blueprint-input` (string-ascii 200): Project description (1-200 characters)
- `capital-target-amount` (uint): Required funding amount
- `projected-profit-amount-input` (uint): Expected profit
- `venture-duration-in-blocks` (uint): Project timeline

**Returns:** `(response uint uint)` - Returns venture ID on success

**Validations:**
- Caller must be active artisan
- All string lengths must be within bounds
- Amounts must be valid
- Duration must be within limits

#### contribute-funds-to-crafting-venture

Allows artisans to invest in ventures.

**Parameters:**
- `venture-id-input` (uint): Target venture identifier
- `contribution-amount` (uint): Investment amount

**Returns:** `(response bool uint)`

**Validations:**
- Caller must be active artisan
- Venture must be in FUNDING phase
- Contribution must not exceed funding target

#### record-crafting-venture-earnings

Records earnings from venture operations (Venture Master only).

**Parameters:**
- `venture-id-input` (uint): Venture identifier
- `earnings-amount-received` (uint): Earnings to record

**Returns:** `(response bool uint)`

**Validations:**
- Caller must be venture master craftsman
- Venture must be in ACTIVE phase
- Amount must be greater than 0

#### execute-venture-profit-distribution

Distributes accumulated profits to investors (Venture Master only).

**Parameters:**
- `venture-id-input` (uint): Venture identifier

**Returns:** `(response uint uint)` - Returns distributable amount

**Validations:**
- Caller must be venture master craftsman
- Distributable profits must be available

### Governance

#### create-guild-motion

Creates a new governance motion for voting.

**Parameters:**
- `motion-title-input` (string-ascii 100): Motion title (1-100 characters)
- `motion-rationale-input` (string-ascii 300): Motion rationale (1-300 characters)
- `motion-type-input` (string-ascii 30): Motion category
- `optional-target-artisan` (optional principal): Target artisan (if applicable)
- `optional-monetary-amount` (optional uint): Amount (if applicable)

**Motion Types:**
- `ADD_ARTISAN`: Add new guild member
- `REMOVE_ARTISAN`: Remove guild member
- `FUND_ALLOCATION`: Allocate guild funds
- `POLICY_CHANGE`: Modify guild policies
- `OTHER`: General purpose motion

**Returns:** `(response uint uint)` - Returns motion ID on success

**Validations:**
- Caller must be active artisan
- String lengths must be within bounds
- Motion type must be supported
- Target and amount must match motion type requirements

#### cast-artisan-vote-on-motion

Casts a skill-weighted vote on a guild motion.

**Parameters:**
- `motion-id-input` (uint): Motion identifier
- `artisan-voting-affirmatively` (bool): Vote direction (true for support)

**Returns:** `(response bool uint)`

**Validations:**
- Caller must be active artisan
- Motion must be within voting period
- Artisan must not have already voted
- Artisan must have voting power

## Read-Only Functions

### query-artisan-profile-details

Retrieves artisan profile information.

**Parameters:**
- `artisan-principal-input` (principal): Artisan address

**Returns:** `(optional {...})` - Artisan profile data

### query-crafting-venture-details

Retrieves complete venture information.

**Parameters:**
- `venture-id-input` (uint): Venture identifier

**Returns:** `(optional {...})` - Venture data

### query-venture-earnings-tracking-details

Retrieves earnings and distribution history.

**Parameters:**
- `venture-id-input` (uint): Venture identifier

**Returns:** `(optional {...})` - Earnings tracking data

### query-artisan-investment-in-venture

Retrieves specific artisan investment records.

**Parameters:**
- `venture-id-input` (uint): Venture identifier
- `artisan-principal-input` (principal): Artisan address

**Returns:** `(optional {...})` - Investment data

### query-guild-motion-details

Retrieves motion information and voting results.

**Parameters:**
- `motion-id-input` (uint): Motion identifier

**Returns:** `(optional {...})` - Motion data

### query-guild-system-statistics

Retrieves aggregate guild metrics.

**Returns:** Object containing:
- `total-active-artisans`: Current active member count
- `total-outstanding-skill-points`: Total skill points in guild
- `current-treasury-reserve-balance`: Guild treasury balance
- `next-pending-venture-identifier`: Next venture ID
- `next-pending-motion-identifier`: Next motion ID

### check-artisan-has-active-voting-rights

Verifies artisan voting eligibility.

**Parameters:**
- `artisan-principal-input` (principal): Artisan address

**Returns:** `bool` - Voting rights status

### compute-artisan-profit-entitlement-percentage

Calculates artisan's proportional profit share.

**Parameters:**
- `venture-id-input` (uint): Venture identifier
- `artisan-principal-input` (principal): Artisan address

**Returns:** `(optional uint)` - Percentage share (0-100)

### query-motion-total-voting-participation

Calculates total votes cast on a motion.

**Parameters:**
- `motion-id-input` (uint): Motion identifier

**Returns:** `uint` - Total vote count

## Venture Lifecycle

### Phase 1: FUNDING

Ventures begin in FUNDING phase where artisans can contribute capital. Once the required capital is fully collected, the venture automatically transitions to ACTIVE phase.

### Phase 2: ACTIVE

Active ventures can record earnings and distribute profits. The venture master craftsman manages operations and reports earnings to the guild treasury.

### Phase 3: Distribution

Profits are distributed proportionally based on each artisan's investment contribution percentage.

## Governance Process

1. **Motion Creation**: Any active artisan can create a governance motion
2. **Deliberation Period**: 1,008 blocks for discussion and voting
3. **Skill-Weighted Voting**: Votes are weighted by artisan skill points
4. **Outcome**: Motions succeed based on majority support

## Security Considerations

- Guild master has limited administrative powers (deactivation only)
- Individual stake capped at 40% to prevent centralization
- Minimum guild size of 3 artisans ensures distributed governance
- Overflow protection on all arithmetic operations
- Comprehensive input validation on all functions

## Usage Examples

### Enrolling an Artisan

```clarity
(contract-call? .artisan-guild enroll-artisan-in-guild 'SP123...ABC u100)
```

### Creating a Venture

```clarity
(contract-call? .artisan-guild initiate-new-crafting-venture
  "Pottery Workshop"
  "A collaborative pottery venture producing artisan ceramics for local markets"
  u5000
  u2000
  u10000)
```

### Contributing to a Venture

```clarity
(contract-call? .artisan-guild contribute-funds-to-crafting-venture u1 u1000)
```

### Creating a Motion

```clarity
(contract-call? .artisan-guild create-guild-motion
  "Add New Artisan"
  "Proposal to add Jane as a new guild member with pottery expertise"
  "ADD_ARTISAN"
  (some 'SP456...DEF)
  none)
```

### Voting on a Motion

```clarity
(contract-call? .artisan-guild cast-artisan-vote-on-motion u1 true)
```

## Development

### Prerequisites

- Clarity CLI
- Stacks blockchain environment
- Testing framework (Clarinet recommended)

### Testing

Comprehensive test coverage should include:
- Artisan enrollment and deactivation flows
- Venture creation and funding scenarios
- Earnings recording and distribution
- Motion creation and voting mechanics
- Edge cases and error conditions

### Deployment

1. Deploy contract to Stacks blockchain
2. Guild master is set to transaction sender
3. Initialize with minimum 3 artisans
4. Begin venture and governance operations