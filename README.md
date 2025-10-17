# Cambist - Quadratic Voting Platform

A decentralized quadratic voting system for the Stacks blockchain that enables fair and democratic decision-making through mathematically sound voting mechanisms.

## Overview

Cambist implements quadratic voting (QV), an innovative voting mechanism that addresses the limitations of traditional one-person-one-vote systems. In quadratic voting, the cost to cast additional votes increases quadratically, making it economically expensive to dominate any single decision while allowing voters to express the intensity of their preferences.

### What is Quadratic Voting?

In traditional voting, each vote costs the same (1 token = 1 vote). In quadratic voting:
- 1 vote costs 1 credit
- 2 votes cost 4 credits (2²)
- 3 votes cost 9 credits (3²)
- 4 votes cost 16 credits (4²)
- And so on...

This mechanism prevents wealthy participants from dominating decisions while allowing passionate minorities to have their voices heard.

## Key Features

### Democratic Fairness
- **Prevents plutocracy**: Quadratic cost prevents vote buying and dominance by wealthy actors
- **Expresses preference intensity**: Voters can allocate more resources to issues they care deeply about
- **Balances majority and minority**: Makes it expensive to control outcomes while empowering passionate minorities

### Robust Architecture
- **Credit-based system**: Users purchase voting credits with STX tokens
- **Flexible poll creation**: Support for up to 20 options per poll
- **Configurable duration**: Polls can run from 1 day to 365 days
- **Immutable voting**: Once cast, votes cannot be changed
- **Transparent results**: On-chain tracking of all votes and allocations

### Security & Safety
- **Access control**: Owner-only administrative functions
- **Input validation**: All parameters thoroughly validated
- **State consistency**: Atomic operations prevent race conditions
- **Reentrancy protection**: State updates before external calls
- **Emergency controls**: Poll creators and owners can cancel if needed

### Gas Efficiency
- **Optimized data structures**: Maps instead of lists where possible
- **Minimal storage operations**: Efficient read/write patterns
- **Pre-computed values**: Lookup tables for common calculations
- **No recursive loops**: Fold-based iteration for bounded complexity

## Use Cases

### 1. DAO Governance
Enable fair resource allocation and decision-making in decentralized autonomous organizations. Community members can express how strongly they feel about proposals without wealthy members dominating every vote.

### 2. Quadratic Funding Rounds
Implement democratic funding mechanisms where community preference determines grant distributions. Projects that resonate with many people receive more funding, even if individual contributions are small.

### 3. Community Prioritization
Product teams can let users vote on feature priorities, bug fixes, or roadmap items. Users with stronger preferences can allocate more credits while preventing any single user from controlling the outcome.

### 4. Grant Distribution
Fairly distribute community funds across multiple projects or initiatives based on collective preference intensity rather than simple majority or whale dominance.

### 5. NFT Community Decisions
NFT projects can use Cambist for community governance decisions, collaboration opportunities, and artistic direction while ensuring fair representation.

## Smart Contract Architecture

### Core Components

#### Credit System
Users purchase voting credits with STX tokens at a 1:1 ratio (minus platform fees). Credits persist across polls and can be allocated to any active poll.

#### Poll Management
Polls are created with a title, description, duration, and list of options. Each poll has a unique ID and tracks participation, credit allocation, and voting status.

#### Voting Mechanism
Users allocate credits across poll options. The quadratic formula automatically converts credits to votes (votes = √credits). Each user can vote once per poll.

#### Result Finalization
After a poll ends, anyone can trigger finalization. The contract determines the winning option (most votes) and locks the results permanently.

### Data Maps

- **polls**: Stores poll metadata, status, and results
- **poll-options**: Individual options for each poll with vote counts
- **user-votes**: Tracks whether users have voted and credit usage
- **vote-allocations**: Detailed breakdown of how users allocated credits
- **user-credits**: Credit balances for each user
- **poll-participants**: Tracks poll participation for analytics

## Contract Functions

### Public Functions

#### Credit Management

**`purchase-credits`**
```clarity
(purchase-credits (amount uint))
```
Purchase voting credits by transferring STX to the contract. A small platform fee is deducted, and the remaining credits are added to your balance.

**`get-user-credits`**
```clarity
(get-user-credits (user principal))
```
Check the credit balance for any user.

#### Poll Management

**`create-poll`**
```clarity
(create-poll (title (string-ascii 256))
             (description (string-utf8 1024))
             (duration uint)
             (options (list 20 (string-utf8 256))))
```
Create a new poll with specified parameters. Duration is measured in blocks (approximately 10 minutes per block on Stacks).

**`cancel-poll`**
```clarity
(cancel-poll (poll-id uint))
```
Emergency cancellation by poll creator or contract owner. Only works on active polls.

#### Voting

**`cast-vote`**
```clarity
(cast-vote (poll-id uint)
           (vote-distribution (list 20 {option-id: uint, credits: uint})))
```
Cast your vote by distributing credits across poll options. You can allocate different amounts to multiple options in a single transaction.

#### Results

**`finalize-poll`**
```clarity
(finalize-poll (poll-id uint))
```
Finalize a poll after it ends. Determines the winning option and locks results. Can be called by anyone.

### Read-Only Functions

**`get-poll`** - Retrieve poll details
**`get-poll-option`** - Get specific option information
**`get-user-vote`** - Check user's vote status for a poll
**`get-vote-allocation`** - See how a user allocated credits to a specific option
**`has-user-voted`** - Check if a user has voted on a poll
**`calculate-credits-needed`** - Calculate credits needed for desired number of votes
**`calculate-votes-from-credits`** - Calculate votes that will result from credit allocation

### Admin Functions

**`set-platform-fee`** - Update platform fee percentage (owner only, max 10%)
**`withdraw-treasury`** - Withdraw accumulated platform fees (owner only)

## Usage Examples

### Creating a Poll

```clarity
(contract-call? .cambist create-poll
  "Choose Next Feature"
  u"Vote on which feature we should build next. Options include mobile app, API improvements, and new integrations."
  u1440  ;; ~10 days
  (list 
    u"Mobile Application"
    u"Enhanced API"
    u"Third-party Integrations"
    u"Documentation Overhaul"
  )
)
```

### Purchasing Credits

```clarity
;; Purchase 100 credits (costs 100 STX + 2.5% fee)
(contract-call? .cambist purchase-credits u100)
```

### Casting a Vote

```clarity
;; Allocate 25 credits across three options
;; Option 0: 9 credits = 3 votes
;; Option 1: 16 credits = 4 votes  
;; Option 2: 0 credits = 0 votes
(contract-call? .cambist cast-vote 
  u0  ;; poll-id
  (list 
    {option-id: u0, credits: u9}
    {option-id: u1, credits: u16}
  )
)
```

### Checking Results

```clarity
;; Get poll details
(contract-call? .cambist get-poll u0)

;; Get specific option results
(contract-call? .cambist get-poll-option u0 u1)

;; Finalize poll after it ends
(contract-call? .cambist finalize-poll u0)
```

## Technical Specifications

### Constants

- **MAX_OPTIONS**: 20 options per poll
- **MIN_POLL_DURATION**: 144 blocks (~1 day)
- **MAX_POLL_DURATION**: 52,560 blocks (~365 days)
- **DEFAULT_PLATFORM_FEE**: 2.5% (250 basis points)

### Error Codes

| Code | Name | Description |
|------|------|-------------|
| u100 | ERR_UNAUTHORIZED | Caller lacks permission |
| u101 | ERR_POLL_NOT_FOUND | Poll ID doesn't exist |
| u102 | ERR_POLL_ENDED | Poll has already ended |
| u103 | ERR_POLL_NOT_ENDED | Poll hasn't ended yet |
| u104 | ERR_ALREADY_VOTED | User already voted on this poll |
| u105 | ERR_INVALID_OPTION | Option ID doesn't exist |
| u106 | ERR_INSUFFICIENT_CREDITS | Not enough credits to vote |
| u107 | ERR_POLL_ACTIVE | Poll is still active |
| u108 | ERR_INVALID_DURATION | Duration outside allowed range |
| u109 | ERR_INVALID_CREDITS | Invalid credit amount |
| u110 | ERR_NO_OPTIONS | Poll has no options |
| u111 | ERR_TOO_MANY_OPTIONS | More than 20 options |
| u112 | ERR_POLL_NOT_ACTIVE | Poll is not active |
| u113 | ERR_TRANSFER_FAILED | STX transfer failed |
| u114 | ERR_INVALID_AMOUNT | Invalid amount specified |

## Mathematical Foundation

### Quadratic Cost Function

The core mechanism uses the relationship:
```
votes = √credits
credits = votes²
```

This creates a quadratic cost structure:
- Linear increase in votes requires quadratic increase in credits
- Marginal cost of each additional vote increases linearly
- Makes it expensive to dominate any single option

### Square Root Implementation

The contract uses an efficient lookup table for square root approximation:
- Exact values for perfect squares up to 400
- Approximations for common ranges (up to 10,000)
- Fallback division for larger values
- No recursion, ensuring gas efficiency and Clarity compatibility

## Security Considerations

### Attack Vectors Mitigated

1. **Sybil Attacks**: Mitigated through credit cost - creating multiple accounts doesn't help since credits must be purchased
2. **Vote Manipulation**: One vote per user per poll, immutable after casting
3. **Front-running**: Block height-based timing prevents manipulation
4. **Reentrancy**: State updates occur before external calls
5. **Integer Overflow**: Clarity's native protections prevent overflow

### Best Practices

- Always verify poll status before voting
- Check credit balance before attempting to vote
- Understand the quadratic cost before allocating credits
- Review poll details and options carefully
- Remember that votes are immutable once cast

## Governance & Economics

### Platform Fee Model

The contract charges a small fee (default 2.5%) on credit purchases. This fee:
- Funds ongoing platform development
- Prevents spam poll creation
- Ensures sustainable operation
- Can be adjusted by contract owner (max 10%)

### Credit Economics

Credits are intentionally non-refundable to:
- Prevent gaming the system through credit cycling
- Ensure voters have "skin in the game"
- Maintain economic incentives for thoughtful voting
- Prevent last-minute mass withdrawals that could manipulate results

## Integration Guide

### For DApps

1. **Connect to Contract**: Import the contract interface in your application
2. **Credit Management**: Implement UI for purchasing credits
3. **Poll Display**: Show active polls with options and current results
4. **Voting Interface**: Create intuitive credit allocation interface
5. **Results Dashboard**: Display finalized results and participation metrics

### For DAOs

1. **Governance Integration**: Use Cambist for proposal voting
2. **Treasury Decisions**: Implement quadratic funding rounds
3. **Community Polls**: Regular sentiment checks and priority voting
4. **Multi-option Decisions**: Complex decisions with many alternatives

## Future Enhancements

Potential upgrades for future versions:

- **Delegated Voting**: Allow credit delegation to trusted representatives
- **Time-weighted Credits**: Credits gain voting power over time
- **Multi-token Support**: Accept various tokens for credit purchase
- **Anonymous Voting**: Zero-knowledge proofs for voter privacy
- **Conviction Voting**: Credits lock for extended periods for more influence
- **Ranked Choice**: Combine quadratic voting with ranked preference
- **Meta-governance**: Vote on platform parameters and fee structure
