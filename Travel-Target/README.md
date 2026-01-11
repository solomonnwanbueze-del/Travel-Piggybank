# Travel Goals Savings Platform

A decentralized savings protocol built on the Stacks blockchain enabling users to create destination-based financial goals with milestone rewards, community contributions, and completion bonuses.

## Overview

The Travel Goals Savings Platform allows users to set travel savings goals with specific targets and deadlines. Contributors can deposit STX tokens toward their goals or support others' travel dreams. The platform tracks progress through milestone achievements and rewards users with completion bonuses.

## Core Features

### Goal Management
- Create travel savings goals with customizable targets and deadlines
- Set destination information and descriptive details
- Track up to 10 active goals per user
- Cancel goals when needed

### Contribution System
- Minimum deposit requirement of 1,000,000 micro-STX
- Support personal goals or contribute to others' travel plans
- Automatic progress tracking and milestone detection
- Real-time balance updates

### Milestone Rewards
- Four milestone levels: 25%, 50%, 75%, and 100% completion
- Proportional rewards based on contribution amount
- One-time claim per milestone achievement
- Automated milestone tracking

### Bonus Structure
- 5% completion bonus for goal owners upon reaching 100%
- 10% early withdrawal penalty (if applicable)
- Dedicated rewards pool for milestone incentives
- Platform-wide statistics tracking

## Contract Architecture

### Data Structures

**travel-goals**
- Stores goal information including owner, title, description, target amount, current balance, deadline, status, and destination
- Tracks completion state and bonus claim status

**user-goals-index**
- Maintains user's goal count and list of active goal IDs
- Enables efficient goal retrieval per user

**user-stats**
- Aggregates total deposits, completed goals, and rewards earned
- Provides user performance metrics

**goal-contributions**
- Records individual contribution amounts per goal
- Tracks deposit frequency and timestamps

**goal-milestones**
- Monitors progress checkpoints at 25%, 50%, 75%, and 100%
- Prevents duplicate milestone claims

### Status Constants

- `STATUS-ACTIVE` (u1): Goal is accepting contributions
- `STATUS-COMPLETED` (u2): Goal has reached target amount
- `STATUS-CANCELLED` (u3): Goal has been cancelled by owner

## Public Functions

### create-travel-goal

```clarity
(create-travel-goal 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (target-amount uint)
  (deadline-block uint)
  (destination (string-ascii 50))
)
```

Creates a new travel savings goal.

**Parameters:**
- `title`: Goal title (1-100 characters)
- `description`: Detailed description (1-500 characters)
- `target-amount`: Target savings amount (minimum 1,000,000 micro-STX)
- `deadline-block`: Future block height deadline
- `destination`: Travel destination (1-50 characters)

**Returns:** Goal ID

**Validations:**
- Title, description, and destination must be non-empty and within length limits
- Target amount must meet minimum deposit requirement
- Deadline must be a positive block height
- User must have fewer than 10 active goals

### contribute-to-goal

```clarity
(contribute-to-goal (goal-id uint) (deposit-amount uint))
```

Deposits STX toward a specific goal.

**Parameters:**
- `goal-id`: Target goal identifier
- `deposit-amount`: Amount to contribute (minimum 1,000,000 micro-STX)

**Returns:** New total balance

**Validations:**
- Goal must exist and be active
- Deposit must meet minimum amount
- Goal ID must be valid

**Effects:**
- Transfers STX to contract
- Updates goal balance and status
- Records contribution details
- Updates milestone progress
- Auto-completes goal if target reached

### withdraw-contribution

```clarity
(withdraw-contribution (goal-id uint))
```

Withdraws user's total contribution from a goal.

**Parameters:**
- `goal-id`: Goal to withdraw from

**Returns:** Withdrawal amount

**Validations:**
- User must have existing contribution
- Goal must exist

**Effects:**
- Transfers STX back to user
- Applies completion bonus if goal owner and goal completed
- Removes contribution record
- Updates goal balance

### claim-milestone-reward

```clarity
(claim-milestone-reward (goal-id uint) (milestone-percent uint))
```

Claims reward for reaching a milestone threshold.

**Parameters:**
- `goal-id`: Goal with achieved milestone
- `milestone-percent`: Milestone level (25, 50, 75, or 100)

**Returns:** Reward amount

**Validations:**
- User must have contribution to the goal
- Milestone must be reached
- Milestone percentage must be valid (25, 50, 75, or 100)

**Effects:**
- Transfers reward from contract
- Updates rewards pool balance
- Records reward claim

### cancel-goal

```clarity
(cancel-goal (goal-id uint))
```

Cancels an active goal.

**Parameters:**
- `goal-id`: Goal to cancel

**Returns:** Success boolean

**Validations:**
- Caller must be goal owner
- Goal must be active

**Effects:**
- Sets status to CANCELLED
- Removes from user's active goals list

### fund-rewards-pool

```clarity
(fund-rewards-pool (amount uint))
```

Adds funds to the rewards pool (owner only).

**Parameters:**
- `amount`: STX amount to add

**Returns:** Success boolean

**Restrictions:** Contract owner only

### emergency-withdraw

```clarity
(emergency-withdraw (recipient-address principal) (amount uint))
```

Emergency withdrawal function (owner only).

**Parameters:**
- `recipient-address`: Withdrawal destination
- `amount`: Amount to withdraw

**Returns:** Success boolean

**Restrictions:** Contract owner only

## Read-Only Functions

### get-goal-details

```clarity
(get-goal-details (goal-id uint))
```

Retrieves complete goal information.

**Returns:** Optional goal data map

### get-user-goals

```clarity
(get-user-goals (user-address principal))
```

Gets user's goal index with count and active goal IDs.

**Returns:** Optional user goals data

### get-user-statistics

```clarity
(get-user-statistics (user-address principal))
```

Retrieves user's platform statistics.

**Returns:** Optional stats map with total deposits, completed goals, and rewards

### get-contribution-details

```clarity
(get-contribution-details (goal-id uint) (contributor-address principal))
```

Gets contribution details for specific user and goal.

**Returns:** Optional contribution data

### get-goal-milestones

```clarity
(get-goal-milestones (goal-id uint))
```

Retrieves milestone achievement status.

**Returns:** Optional milestone data map

### get-platform-statistics

```clarity
(get-platform-statistics)
```

Gets overall platform metrics.

**Returns:** Map with total goals, deposits, contract balance, and rewards pool

### get-goal-progress

```clarity
(get-goal-progress (goal-id uint))
```

Calculates current progress percentage and remaining amount.

**Returns:** Optional progress data with percentage, amount remaining, and completion status

## Constants

### Limits
- `min-deposit-amount`: u1000000 (1 STX)
- `max-goals-per-user`: u10
- `max-goal-id`: u1000000
- `max-reward-amount`: u1000000000

### Percentages
- `goal-completion-bonus-percent`: u5 (5%)
- `early-withdrawal-penalty-percent`: u10 (10%)

## Error Codes

- `ERR-UNAUTHORIZED-ACCESS` (u100): Caller lacks required permissions
- `ERR-INVALID-DEPOSIT-AMOUNT` (u101): Deposit below minimum or invalid amount
- `ERR-GOAL-NOT-FOUND` (u102): Goal ID does not exist
- `ERR-DUPLICATE-GOAL` (u103): Goal already exists
- `ERR-INSUFFICIENT-BALANCE` (u104): Insufficient funds for operation
- `ERR-GOAL-NOT-ACTIVE` (u105): Goal is not in active status
- `ERR-GOAL-ALREADY-COMPLETED` (u106): Goal already completed
- `ERR-INVALID-DEADLINE` (u107): Invalid deadline block height
- `ERR-DEADLINE-PASSED` (u108): Deadline has passed
- `ERR-EARLY-WITHDRAWAL` (u109): Early withdrawal attempted
- `ERR-MILESTONE-NOT-AVAILABLE` (u110): Milestone not available for claim
- `ERR-MILESTONE-NOT-REACHED` (u111): Milestone threshold not met
- `ERR-INVALID-INPUT` (u112): Invalid input parameters
- `ERR-INVALID-GOAL-ID` (u113): Goal ID validation failed
- `ERR-STRING-VALIDATION-FAILED` (u114): String length or format validation failed