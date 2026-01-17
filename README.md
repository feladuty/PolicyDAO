# PolicyDAO

Academic policy voting platform enabling transparent institutional decision-making through community participation and escrow-locked policy implementation.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage](#usage)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Considerations](#security-considerations)
- [License](#license)

## Overview

PolicyDAO is a decentralized autonomous organization (DAO) smart contract built on the Stacks blockchain using Clarity. It provides academic institutions with a transparent, secure, and democratic platform for proposing, voting on, and implementing institutional policies.

The platform features an escrow mechanism that ensures accountability by locking funds during the voting process, which are then released upon successful policy implementation or returned if the policy is rejected.

## Features

### Member Management
- Self-registration system for community members
- Member activity tracking (proposals created, votes cast)
- Admin-controlled member deactivation
- Active member verification for all governance actions

### Policy Proposal System
- Create detailed policy proposals with title and description
- Configurable escrow amounts for each policy
- Proposal lifecycle management (Draft, Voting, Approved, Rejected, Implemented)
- Proposer-controlled voting initiation

### Escrow Mechanism
- STX token locking for policy proposals
- Automatic escrow return on policy rejection
- Escrow release to implementers upon successful implementation
- Treasury balance tracking

### Voting System
- One-member-one-vote democratic process
- Configurable voting duration (block-based)
- 51% approval threshold for policy acceptance
- 25% quorum requirement for valid voting outcomes
- Vote tracking and prevention of double voting

### Transparency
- All policy details publicly queryable
- Real-time voting results accessible
- Complete audit trail of votes and decisions

## Technical Specifications

| Specification | Value |
|--------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Minimum Approval | 51% |
| Minimum Quorum | 25% |
| Token | STX |

### Policy Status Codes

| Status | Code | Description |
|--------|------|-------------|
| Draft | 0 | Initial state after proposal creation |
| Voting | 1 | Active voting period |
| Approved | 2 | Voting passed, awaiting implementation |
| Rejected | 3 | Voting failed or quorum not met |
| Implemented | 4 | Policy executed and escrow released |

### Error Codes

| Error | Code | Description |
|-------|------|-------------|
| ERR_NOT_AUTHORIZED | u100 | Caller lacks required permissions |
| ERR_POLICY_NOT_FOUND | u101 | Specified policy does not exist |
| ERR_ALREADY_VOTED | u102 | Member has already voted on this policy |
| ERR_VOTING_CLOSED | u103 | Voting period has ended |
| ERR_VOTING_ACTIVE | u104 | Voting is currently in progress |
| ERR_INSUFFICIENT_ESCROW | u105 | Escrow not funded |
| ERR_POLICY_NOT_APPROVED | u106 | Policy was not approved |
| ERR_ESCROW_NOT_RELEASED | u107 | Escrow already released |
| ERR_INVALID_AMOUNT | u108 | Invalid escrow amount specified |
| ERR_NOT_MEMBER | u109 | Caller is not a registered member |
| ERR_ALREADY_MEMBER | u110 | Principal already registered |
| ERR_ESCROW_ALREADY_FUNDED | u111 | Escrow already funded for policy |
| ERR_TRANSFER_FAILED | u112 | STX transfer operation failed |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (optional, for deployment)
- Node.js (v16 or higher) for testing

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/PolicyDAO.git
cd PolicyDAO
```

2. Install Clarinet (if not already installed):
```bash
# macOS
brew install clarinet

# Linux/Windows
# Download from https://github.com/hirosystems/clarinet/releases
```

3. Verify the installation:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage

### Workflow Overview

1. **Register as Member** - Users register to participate in governance
2. **Create Policy** - Members propose new policies with escrow requirements
3. **Fund Escrow** - Proposer or supporter funds the policy escrow
4. **Start Voting** - Proposer initiates the voting period
5. **Cast Votes** - Members vote for or against the policy
6. **Finalize Voting** - Anyone can finalize after voting period ends
7. **Implement Policy** - Contract owner marks policy as implemented and releases escrow

### Example Interactions

#### Register as a Member
```clarity
(contract-call? .PolicyDAO register-member)
```

#### Create a Policy Proposal
```clarity
(contract-call? .PolicyDAO create-policy
    "Increase Library Hours"
    "Proposal to extend library operating hours from 8 AM to midnight on weekdays to better serve student needs during exam periods."
    u1000000  ;; 1 STX escrow
    u144)     ;; ~24 hours voting (assuming 10 min blocks)
```

#### Fund the Escrow
```clarity
(contract-call? .PolicyDAO fund-escrow u1)
```

#### Start the Voting Period
```clarity
(contract-call? .PolicyDAO start-voting u1 u1008) ;; ~7 days voting period
```

#### Vote on a Policy
```clarity
;; Vote in favor
(contract-call? .PolicyDAO vote u1 true)

;; Vote against
(contract-call? .PolicyDAO vote u1 false)
```

#### Finalize Voting
```clarity
(contract-call? .PolicyDAO finalize-voting u1)
```

#### Implement an Approved Policy (Admin Only)
```clarity
(contract-call? .PolicyDAO implement-policy u1 'SP2IMPLEMENTER...)
```

## Contract Functions

### Public Functions

#### `register-member`
Registers the caller as a community member.

**Parameters:** None

**Returns:** `(response bool uint)` - Returns `true` on success

**Errors:**
- `ERR_ALREADY_MEMBER` (u110) - If the caller is already registered

---

#### `create-policy`
Creates a new policy proposal.

**Parameters:**
- `title` (string-ascii 100) - Policy title
- `description` (string-ascii 500) - Detailed policy description
- `escrow-amount` (uint) - Required escrow amount in microSTX
- `voting-duration` (uint) - Voting period length in blocks

**Returns:** `(response uint uint)` - Returns the new policy ID on success

**Errors:**
- `ERR_NOT_MEMBER` (u109) - Caller must be an active member
- `ERR_INVALID_AMOUNT` (u108) - Escrow amount must be greater than 0

---

#### `fund-escrow`
Funds the escrow for a specific policy proposal.

**Parameters:**
- `policy-id` (uint) - The ID of the policy to fund

**Returns:** `(response bool uint)` - Returns `true` on success

**Errors:**
- `ERR_POLICY_NOT_FOUND` (u101) - Policy does not exist
- `ERR_ESCROW_ALREADY_FUNDED` (u111) - Escrow already funded
- `ERR_VOTING_ACTIVE` (u104) - Cannot fund during voting

---

#### `start-voting`
Initiates the voting period for a policy.

**Parameters:**
- `policy-id` (uint) - The ID of the policy
- `voting-duration` (uint) - Length of voting period in blocks

**Returns:** `(response bool uint)` - Returns `true` on success

**Errors:**
- `ERR_POLICY_NOT_FOUND` (u101) - Policy does not exist
- `ERR_NOT_AUTHORIZED` (u100) - Only the proposer can start voting
- `ERR_INSUFFICIENT_ESCROW` (u105) - Escrow must be funded first
- `ERR_VOTING_ACTIVE` (u104) - Voting already started

---

#### `vote`
Casts a vote on an active policy proposal.

**Parameters:**
- `policy-id` (uint) - The ID of the policy
- `vote-for` (bool) - `true` to vote in favor, `false` to vote against

**Returns:** `(response bool uint)` - Returns `true` on success

**Errors:**
- `ERR_NOT_MEMBER` (u109) - Caller must be an active member
- `ERR_POLICY_NOT_FOUND` (u101) - Policy does not exist
- `ERR_VOTING_CLOSED` (u103) - Voting period has ended
- `ERR_ALREADY_VOTED` (u102) - Caller already voted

---

#### `finalize-voting`
Finalizes the voting process and determines the outcome.

**Parameters:**
- `policy-id` (uint) - The ID of the policy to finalize

**Returns:** `(response uint uint)` - Returns the new status (2 for approved, 3 for rejected)

**Errors:**
- `ERR_POLICY_NOT_FOUND` (u101) - Policy does not exist
- `ERR_VOTING_CLOSED` (u103) - Voting not in progress
- `ERR_VOTING_ACTIVE` (u104) - Voting period not yet ended

---

#### `implement-policy`
Marks an approved policy as implemented and releases escrow.

**Parameters:**
- `policy-id` (uint) - The ID of the policy
- `implementer` (principal) - Address to receive the escrow funds

**Returns:** `(response bool uint)` - Returns `true` on success

**Errors:**
- `ERR_NOT_AUTHORIZED` (u100) - Only contract owner can call
- `ERR_POLICY_NOT_FOUND` (u101) - Policy does not exist
- `ERR_POLICY_NOT_APPROVED` (u106) - Policy must be approved
- `ERR_ESCROW_NOT_RELEASED` (u107) - Escrow already released

---

#### `deactivate-member`
Deactivates a member (admin function).

**Parameters:**
- `member-address` (principal) - Address of the member to deactivate

**Returns:** `(response bool uint)` - Returns `true` on success

**Errors:**
- `ERR_NOT_AUTHORIZED` (u100) - Only contract owner can call
- `ERR_NOT_MEMBER` (u109) - Member not found

---

### Read-Only Functions

#### `get-policy`
Returns detailed information about a specific policy.

**Parameters:** `policy-id` (uint)

**Returns:** Optional policy tuple containing proposer, title, description, escrow details, status, vote counts, and timing information.

---

#### `get-member`
Returns member information.

**Parameters:** `member-address` (principal)

**Returns:** Optional member tuple containing registration date, active status, proposals created, and votes cast.

---

#### `has-voted`
Checks if a member has voted on a specific policy.

**Parameters:** `policy-id` (uint), `voter` (principal)

**Returns:** `bool`

---

#### `get-vote`
Returns a member's vote on a specific policy.

**Parameters:** `policy-id` (uint), `voter` (principal)

**Returns:** Optional vote tuple containing the vote boolean.

---

#### `get-escrow`
Returns escrow details for a policy.

**Parameters:** `policy-id` (uint)

**Returns:** Optional escrow tuple containing depositor, amount, and release status.

---

#### `get-policy-count`
Returns the total number of policies created.

**Returns:** `uint`

---

#### `get-total-members`
Returns the total number of active members.

**Returns:** `uint`

---

#### `get-treasury-balance`
Returns the current treasury balance (total locked escrow).

**Returns:** `uint`

---

#### `is-voting-active`
Checks if voting is currently active for a policy.

**Parameters:** `policy-id` (uint)

**Returns:** `bool`

---

#### `is-active-member`
Checks if a principal is an active member.

**Parameters:** `member-address` (principal)

**Returns:** `bool`

---

#### `get-voting-results`
Returns current voting results for a policy.

**Parameters:** `policy-id` (uint)

**Returns:** Response containing votes for, votes against, total votes, and current status.

## Deployment Guide

### Testnet Deployment

1. Configure your deployment settings in `Clarinet.toml`:
```toml
[project]
name = "PolicyDAO"
requirements = []

[[project.cache_location]]
path = ".cache"

[contracts.PolicyDAO]
path = "contracts/PolicyDAO.clar"
```

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Generate a mainnet deployment plan:
```bash
clarinet deployments generate --mainnet
```

2. Review the deployment plan carefully in `deployments/default.mainnet-plan.yaml`

3. Deploy to mainnet:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

### Post-Deployment Verification

1. Verify the contract is deployed:
```bash
stx call_read_only_function <contract-address> PolicyDAO get-policy-count
```

2. Test basic functionality on testnet before mainnet deployment.

## Security Considerations

### Access Control
- The contract implements role-based access control with a contract owner who has administrative privileges.
- Only the contract owner (deployer) can mark policies as implemented and release escrow to implementers.
- Only the contract owner can deactivate members.
- Only active members can create proposals and vote.
- Only the original proposer can initiate voting on their policy.

### Escrow Safety
- Escrow funds are locked in the contract until voting concludes.
- If a policy is rejected, funds are automatically returned to the depositor.
- If a policy is approved, funds remain locked until the contract owner marks it as implemented.
- The escrow cannot be double-released due to the `released` flag check.

### Voting Integrity
- Double voting is prevented through the `member-votes` map.
- Quorum requirements ensure sufficient participation before a vote is valid.
- Block-height-based timing prevents manipulation of voting periods.
- Votes cannot be changed once cast.

### Recommendations
- Deploy with a multi-signature wallet as the contract owner for critical administrative functions.
- Implement time-locks for administrative actions in production environments.
- Consider adding a pause mechanism for emergency situations.
- Regularly audit member activity and implement governance for member disputes.
- Test thoroughly on testnet before mainnet deployment.

### Known Limitations
- The contract owner role is centralized; consider upgrading to a multi-sig or DAO-based admin model.
- No mechanism exists to cancel a policy once voting has started.
- String lengths are limited (100 characters for title, 500 for description).
- No delegation mechanism for voting power.

## License

This project is licensed under the MIT License. See the LICENSE file for details.

---

Built with Clarity on Stacks Blockchain
