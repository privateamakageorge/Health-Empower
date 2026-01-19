# Healthcare Fundraising Platform Smart Contract

A decentralized medical crowdfunding platform built on the Stacks blockchain, enabling transparent healthcare fundraising with automated fund distribution, contributor tracking, medical verification workflows, and refund mechanisms for unsuccessful campaigns.

## Overview

This smart contract provides a complete infrastructure for creating and managing medical fundraising campaigns on the blockchain. It ensures transparency, security, and fair fund distribution while protecting both campaign creators and contributors through verification processes and refund mechanisms.

## Features

### Core Functionality

- **Campaign Creation**: Launch medical fundraising campaigns with customizable goals and durations
- **Contribution System**: Accept contributions from multiple donors with full transparency
- **Fund Withdrawal**: Automated fund distribution to campaign beneficiaries with platform fee deduction
- **Refund Mechanism**: Automatic refund eligibility for failed or rejected campaigns
- **Medical Verification**: Administrator-controlled verification system for campaign legitimacy
- **Campaign Termination**: Ability to cancel campaigns when necessary

### Transparency and Tracking

- Individual contribution records for every donor
- Comprehensive campaign statistics and progress tracking
- Platform-wide analytics and fundraising metrics
- User portfolio tracking for created campaigns
- Contributor lifetime statistics across all campaigns

## Technical Specifications

### Campaign Constraints

- **Minimum Campaign Goal**: 1,000,000 microSTX (1 STX)
- **Maximum Campaign Goal**: 1,000,000,000,000 microSTX (1,000,000 STX)
- **Minimum Duration**: 144 blocks (approximately 1 day)
- **Maximum Duration**: 144,000 blocks (approximately 1,000 days)
- **Maximum Campaigns per User**: 50 campaigns

### Campaign Statuses

- **Active (1)**: Campaign is accepting contributions
- **Fully Funded (2)**: Campaign has reached its funding goal
- **Deadline Passed (3)**: Campaign duration has expired
- **Terminated (4)**: Campaign has been cancelled

### Medical Verification States

- **Pending (1)**: Awaiting verification review
- **Approved (2)**: Campaign verified as legitimate
- **Rejected (3)**: Campaign failed verification

### Platform Fee

- Default platform fee: 2.5% (250 basis points)
- Adjustable by contract administrator
- Maximum allowed fee: 10% (1000 basis points)

## Public Functions

### Campaign Management

#### launch-medical-campaign

Creates a new medical fundraising campaign.

**Parameters:**
- `campaign-title` (string-ascii 100): Campaign title (1-100 characters)
- `medical-description` (string-ascii 500): Medical situation description (1-500 characters)
- `funding-goal` (uint): Target amount in microSTX
- `campaign-duration` (uint): Duration in blocks

**Returns:** Campaign ID (uint)

**Errors:**
- ERR-INVALID-STRING-INPUT: Invalid title or description length
- ERR-INVALID-GOAL-AMOUNT: Goal outside allowed range
- ERR-INVALID-DURATION: Duration outside allowed range
- ERR-CAMPAIGN-ALREADY-EXISTS: Campaign ID conflict

#### contribute-to-campaign

Make a contribution to an active campaign.

**Parameters:**
- `campaign-identifier` (uint): Target campaign ID
- `contribution-amount` (uint): Amount to contribute in microSTX

**Returns:** Updated total funding amount

**Errors:**
- ERR-CAMPAIGN-NOT-FOUND: Campaign does not exist
- ERR-INVALID-AMOUNT: Contribution amount is zero or invalid
- ERR-CAMPAIGN-NOT-ACTIVE: Campaign is not accepting contributions
- ERR-CAMPAIGN-EXPIRED: Campaign deadline has passed
- ERR-GOAL-ALREADY-REACHED: Campaign is already fully funded

#### withdraw-campaign-funds

Withdraw raised funds from a campaign (beneficiary only).

**Parameters:**
- `campaign-identifier` (uint): Campaign ID
- `withdrawal-amount` (uint): Amount to withdraw in microSTX

**Returns:** Net amount transferred to beneficiary after fees

**Requirements:**
- Caller must be campaign owner
- Campaign must be fully funded OR medically verified
- Sufficient funds must be available

**Errors:**
- ERR-UNAUTHORIZED-ACCESS: Not the campaign owner
- ERR-INSUFFICIENT-FUNDS: Not enough funds available
- ERR-WITHDRAWAL-NOT-ALLOWED: Campaign not eligible for withdrawal

#### request-contribution-refund

Request a refund for contributions to failed campaigns.

**Parameters:**
- `campaign-identifier` (uint): Campaign ID

**Returns:** Refund amount

**Eligibility:**
- Campaign deadline has passed, OR
- Campaign has been terminated, OR
- Campaign medical verification was rejected
- Campaign did not reach funding goal

**Errors:**
- ERR-NO-CONTRIBUTION-FOUND: No contribution record exists
- ERR-REFUND-NOT-AVAILABLE: Campaign not eligible for refunds

### Administrative Functions

#### set-medical-verification

Update the medical verification status of a campaign (administrator only).

**Parameters:**
- `campaign-identifier` (uint): Campaign ID
- `verification-status` (uint): New status (1=pending, 2=approved, 3=rejected)

**Returns:** Updated verification status

**Authorization:** Contract owner only

#### terminate-campaign

Terminate an active campaign (administrator or campaign creator only).

**Parameters:**
- `campaign-identifier` (uint): Campaign ID

**Returns:** Campaign ID

**Authorization:** Contract owner or campaign creator

#### update-platform-fee

Update the platform fee percentage (administrator only).

**Parameters:**
- `new-fee-basis-points` (uint): New fee in basis points (max 1000 = 10%)

**Returns:** Updated fee percentage

**Authorization:** Contract owner only

## Read-Only Functions

### fetch-campaign-details

Retrieve complete information about a campaign.

**Parameters:**
- `campaign-identifier` (uint): Campaign ID

**Returns:** Campaign data tuple or none

### fetch-contribution-details

Get contribution details for a specific contributor and campaign.

**Parameters:**
- `campaign-identifier` (uint): Campaign ID
- `contributor` (principal): Contributor address

**Returns:** Contribution data tuple or none

### fetch-user-campaigns

Retrieve all campaigns created by a user.

**Parameters:**
- `campaign-creator` (principal): Creator address

**Returns:** List of campaign IDs or none

### fetch-contributor-statistics

Get aggregate statistics for a contributor.

**Parameters:**
- `contributor` (principal): Contributor address

**Returns:** Statistics tuple containing total contributed and campaigns backed

### fetch-platform-statistics

Retrieve platform-wide statistics.

**Returns:** Tuple containing:
- `total-campaigns`: Total number of campaigns created
- `total-raised`: Total amount raised across all campaigns
- `fee-basis-points`: Current platform fee
- `next-id`: Next campaign ID to be assigned

### check-campaign-active

Check if a campaign is currently accepting contributions.

**Parameters:**
- `campaign-identifier` (uint): Campaign ID

**Returns:** Boolean indicating active status

### calculate-remaining-blocks

Calculate blocks remaining until campaign deadline.

**Parameters:**
- `campaign-identifier` (uint): Campaign ID

**Returns:** Number of remaining blocks or none

### calculate-funding-progress

Calculate campaign funding progress as basis points.

**Parameters:**
- `campaign-identifier` (uint): Campaign ID

**Returns:** Progress in basis points (10000 = 100%) or none

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| 100 | ERR-UNAUTHORIZED-ACCESS | Caller lacks required permissions |
| 101 | ERR-CAMPAIGN-NOT-FOUND | Campaign does not exist |
| 102 | ERR-CAMPAIGN-ALREADY-EXISTS | Campaign ID already in use |
| 103 | ERR-INVALID-GOAL-AMOUNT | Funding goal outside valid range |
| 104 | ERR-INVALID-DURATION | Campaign duration outside valid range |
| 105 | ERR-CAMPAIGN-EXPIRED | Campaign deadline has passed |
| 106 | ERR-CAMPAIGN-NOT-ACTIVE | Campaign not accepting contributions |
| 107 | ERR-INSUFFICIENT-FUNDS | Not enough funds available |
| 108 | ERR-INVALID-AMOUNT | Invalid amount specified |
| 109 | ERR-WITHDRAWAL-NOT-ALLOWED | Withdrawal conditions not met |
| 110 | ERR-REFUND-NOT-AVAILABLE | Refund conditions not met |
| 111 | ERR-ALREADY-CONTRIBUTED | Duplicate contribution attempt |
| 112 | ERR-NO-CONTRIBUTION-FOUND | No contribution record exists |
| 113 | ERR-GOAL-ALREADY-REACHED | Campaign already fully funded |
| 114 | ERR-INVALID-VERIFICATION-STATUS | Invalid verification status value |
| 115 | ERR-INVALID-STRING-INPUT | String input validation failed |

## Usage Examples

### Creating a Campaign

```clarity
(contract-call? .healthcare-fundraising launch-medical-campaign
  "Emergency Surgery Fund"
  "Funds needed for urgent cardiac surgery procedure"
  u50000000  ;; 50 STX goal
  u1440      ;; 10 day duration
)
```

### Contributing to a Campaign

```clarity
(contract-call? .healthcare-fundraising contribute-to-campaign
  u1           ;; Campaign ID
  u5000000     ;; 5 STX contribution
)
```

### Withdrawing Funds

```clarity
(contract-call? .healthcare-fundraising withdraw-campaign-funds
  u1           ;; Campaign ID
  u25000000    ;; Withdraw 25 STX
)
```

### Requesting a Refund

```clarity
(contract-call? .healthcare-fundraising request-contribution-refund
  u1  ;; Campaign ID
)
```