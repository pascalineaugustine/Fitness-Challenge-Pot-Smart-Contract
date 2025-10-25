# Fitness Challenge Pot Smart Contract

A decentralized fitness challenge platform built on Stacks blockchain where participants stake STX tokens and winners split the pot.

## Overview

The Fitness Challenge Pot contract enables users to create fitness challenges with monetary stakes. Participants join by staking STX, complete their fitness goals, and verified winners split the total pot equally.

## Key Features

### 🎯 Challenge Management
- **Create Challenges**: Set custom stake amounts, descriptions, and duration
- **Flexible Duration**: Define challenge length in blocks
- **Active Tracking**: Monitor participant count and total pot value

### 👥 Participant System
- **Join with Stakes**: Lock STX tokens when joining a challenge
- **Fair Distribution**: Winners automatically split the pot equally
- **Refund Protection**: Get refunds if challenge is cancelled or has no winners

### ✅ Verification System
- **Multi-Verifier Support**: Challenge creators can authorize multiple verifiers
- **Completion Validation**: Verifiers confirm which participants completed their goals
- **Winner Declaration**: Only verified completions count towards winnings

### 💰 Fund Management
- **Secure Escrow**: Stakes held in contract until challenge ends
- **Claim Winnings**: Winners withdraw their share after verification
- **Emergency Recovery**: Unclaimed funds can be recovered after ~100 days

## Contract Functions

### Public Functions

#### `create-challenge`
```clarity
(create-challenge (title (string-ascii 100)) 
                 (description (string-ascii 500)) 
                 (stake-amount uint) 
                 (duration-blocks uint))
```
Creates a new fitness challenge. Returns the challenge ID.

**Parameters:**
- `title`: Challenge name (max 100 chars)
- `description`: Challenge details (max 500 chars)
- `stake-amount`: STX required to join (in micro-STX)
- `duration-blocks`: Challenge duration in blocks

---

#### `join-challenge`
```clarity
(join-challenge (challenge-id uint))
```
Join an active challenge by staking the required amount.

**Requirements:**
- Challenge must be active
- Must not have already joined
- Must have sufficient STX balance

---

#### `add-verifier`
```clarity
(add-verifier (challenge-id uint) (verifier principal))
```
Authorize a verifier for the challenge. Only callable by challenge creator.

---

#### `verify-completion`
```clarity
(verify-completion (challenge-id uint) (participant principal))
```
Mark a participant as having completed the challenge. Only callable by authorized verifiers after challenge ends.

---

#### `claim-winnings`
```clarity
(claim-winnings (challenge-id uint))
```
Withdraw winnings as a verified winner after challenge completion.

---

#### `close-challenge`
```clarity
(close-challenge (challenge-id uint))
```
Close a challenge after it ends. Only callable by creator.

---

#### `refund-participant`
```clarity
(refund-participant (challenge-id uint))
```
Request a refund under qualifying conditions:
- Creator cancels before end
- No winners declared after challenge ends

---

#### `emergency-withdraw`
```clarity
(emergency-withdraw (challenge-id uint))
```
Contract owner can withdraw unclaimed funds 100+ days (~144,000 blocks) after challenge ends.

### Read-Only Functions

#### `get-challenge`
```clarity
(get-challenge (challenge-id uint))
```
Returns full challenge details.

#### `get-participant`
```clarity
(get-participant (challenge-id uint) (participant principal))
```
Returns participant data for a specific challenge.

#### `is-verifier`
```clarity
(is-verifier (challenge-id uint) (verifier principal))
```
Check if an address is an authorized verifier.

#### `calculate-winner-share`
```clarity
(calculate-winner-share (challenge-id uint))
```
Calculate per-winner payout amount.

#### `get-challenge-nonce`
```clarity
(get-challenge-nonce)
```
Returns the next challenge ID to be created.

## Usage Example

### 1. Create a Challenge
```clarity
(contract-call? .fitness-challenge-pot create-challenge 
  "30-Day Running Challenge" 
  "Run 5km daily for 30 days"
  u1000000  ;; 1 STX stake
  u4320)    ;; ~30 days in blocks
```

### 2. Join the Challenge
```clarity
(contract-call? .fitness-challenge-pot join-challenge u0)
```

### 3. Add Verifiers (Creator Only)
```clarity
(contract-call? .fitness-challenge-pot add-verifier 
  u0 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### 4. Verify Completion (After Challenge Ends)
```clarity
(contract-call? .fitness-challenge-pot verify-completion 
  u0 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### 5. Claim Winnings
```clarity
(contract-call? .fitness-challenge-pot claim-winnings u0)
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Action requires contract owner |
| u101 | `err-not-found` | Challenge doesn't exist |
| u102 | `err-already-exists` | Entity already exists |
| u103 | `err-unauthorized` | Caller lacks permission |
| u104 | `err-invalid-amount` | Invalid stake or duration |
| u105 | `err-challenge-active` | Challenge hasn't ended |
| u106 | `err-challenge-ended` | Challenge has ended |
| u107 | `err-already-joined` | Already a participant |
| u108 | `err-not-participant` | Not in this challenge |
| u109 | `err-already-verified` | Already verified |
| u110 | `err-insufficient-balance` | Insufficient funds |
| u111 | `err-no-winners` | No winners declared |
| u112 | `err-already-distributed` | Funds already distributed |

## Security Considerations

### Access Control
- Challenge creators control verifier authorization
- Only authorized verifiers can mark winners
- Only winners can claim their share
- Contract owner has emergency withdrawal after timeout

### Fund Safety
- Stakes locked in contract until challenge resolution
- Automatic equal distribution among winners
- Refund mechanisms for cancelled/failed challenges
- Time-locked emergency withdrawal prevents premature recovery

### Best Practices
- Verify challenge details before joining
- Keep track of challenge end blocks
- Only authorize trusted verifiers
- Claim winnings promptly after verification

## Block Time Reference

Stacks blockchain produces blocks approximately every 10 minutes:
- 1 day ≈ 144 blocks
- 1 week ≈ 1,008 blocks
- 1 month ≈ 4,320 blocks
- 100 days ≈ 144,000 blocks

## Testing Checklist

- [ ] Create challenge with valid parameters
- [ ] Join challenge with correct stake
- [ ] Verify unauthorized users cannot verify completions
- [ ] Test winner payout calculation
- [ ] Confirm refund mechanisms work
- [ ] Test emergency withdrawal after timeout
- [ ] Verify all error conditions trigger correctly

