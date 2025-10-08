# SkillzOn Smart Contract

A decentralized professional certification and credential system built on the Stacks blockchain using Clarity smart contracts.

## Overview

SkillzOn enables institutions, educators, and organizations to create verifiable professional certification programs on-chain. Students can enroll, complete milestones, earn certifications, and mint credentials—all in a transparent, decentralized manner.

## Features

- **Decentralized Certification Programs**: Anyone can launch certification programs with custom requirements
- **Milestone-Based Learning**: Track student progress through structured milestones
- **On-Chain Credentials**: Mint verifiable credentials upon completion
- **Performance Metrics**: Automatic skill scoring and tier evaluation
- **Specialization Tracking**: Organize certifications by specialization areas
- **Student Portfolio**: Comprehensive record of enrollments, certifications, and credentials

## Contract Architecture

### Core Components

#### Data Structures

**Certifications**
- `certification-id`: Unique identifier
- `issuer`: Creator of the certification program
- `course-title`: Name of the certification (max 100 characters)
- `syllabus`: Course description (max 500 characters)
- `required-milestones`: Number of milestones needed for completion
- `credential-fee`: Stake amount for credential minting
- `specialization`: Category/field of study (max 50 characters)
- `launched-at`: Block height when created
- `is-open`: Whether the program accepts new enrollments

**Student Enrollments**
- `student`: Student's principal address
- `certification-id`: Associated certification
- `milestones-achieved`: Current progress count
- `certified`: Completion status
- `certified-at`: Block height of certification (if applicable)
- `credential-minted`: Whether credential has been claimed

**Student Records**
- `enrollments-total`: Number of programs enrolled in
- `certifications-earned`: Number of certifications completed
- `total-credentials`: Cumulative credential fees earned
- `enrolled-at`: First enrollment block height

**Performance Metrics**
- `skill-score`: Calculated based on certifications earned
- `tier`: Performance tier level
- `evaluated-at`: Last evaluation block height

## Public Functions

### `launch-certification`

Create a new certification program.

```clarity
(launch-certification 
  (course-title (string-ascii 100))
  (syllabus (string-ascii 500))
  (required-milestones uint)
  (credential-fee uint)
  (specialization (string-ascii 50)))
```

**Parameters:**
- `course-title`: Name of the certification
- `syllabus`: Course description and learning outcomes
- `required-milestones`: Number of milestones required (must be > 0)
- `credential-fee`: STX amount staked for credentials (must be > 0)
- `specialization`: Category (e.g., "Blockchain", "AI", "Web3")

**Returns:** `(ok certification-id)` or error

**Note:** The credential fee is transferred to the contract when launching. This amount will be distributed to students upon credential minting.

### `enroll-certification`

Enroll in an existing certification program.

```clarity
(enroll-certification (certification-id uint))
```

**Parameters:**
- `certification-id`: ID of the certification to enroll in

**Returns:** `(ok true)` or error

**Errors:**
- `ERR_CERTIFICATION_NOT_FOUND`: Invalid or closed certification
- `ERR_ALREADY_ENROLLED`: Student already enrolled

### `complete-milestone`

Record completion of one or more milestones.

```clarity
(complete-milestone (certification-id uint) (milestones-completed uint))
```

**Parameters:**
- `certification-id`: ID of the certification
- `milestones-completed`: Number of milestones to mark as complete

**Returns:** `(ok updated-milestones)` - total milestones achieved

**Behavior:**
- Updates milestone progress
- Automatically certifies student when requirements are met
- Updates performance metrics upon certification
- Cannot be called after already certified

### `mint-credential`

Claim the credential reward for a completed certification.

```clarity
(mint-credential (certification-id uint))
```

**Parameters:**
- `certification-id`: ID of the completed certification

**Returns:** `(ok credential-fee)` - amount of STX received

**Requirements:**
- Must be certified in the program
- Credential not already minted

**Behavior:**
- Transfers credential fee from contract to student
- Marks credential as minted
- Updates student's total credentials count

### `close-certification`

Close a certification program to new enrollments (issuer only).

```clarity
(close-certification (certification-id uint))
```

**Parameters:**
- `certification-id`: ID of the certification to close

**Returns:** `(ok true)` or error

**Access:** Only the certification issuer can close their program

## Read-Only Functions

### `get-certification`
Retrieve certification program details.

```clarity
(get-certification (certification-id uint))
```

### `get-student-enrollment`
Get enrollment status and progress for a student.

```clarity
(get-student-enrollment (student principal) (certification-id uint))
```

### `get-student-records`
Retrieve comprehensive student records.

```clarity
(get-student-records (student principal))
```

### `get-performance-metrics`
Get student's performance evaluation.

```clarity
(get-performance-metrics (student principal))
```

### `get-certification-counter`
Get the total number of certifications launched.

```clarity
(get-certification-counter)
```

### `get-total-credentials-issued`
Get cumulative value of all credentials issued.

```clarity
(get-total-credentials-issued)
```

### `get-specialization-info`
Get statistics for a specialization category.

```clarity
(get-specialization-info (specialization (string-ascii 50)))
```

### `is-certified`
Check if a student has completed a certification.

```clarity
(is-certified (student principal) (certification-id uint))
```

### `get-completion-rate`
Calculate completion percentage for a student's enrollment.

```clarity
(get-completion-rate (student principal) (certification-id uint))
```

**Returns:** `(ok percentage)` - value between 0-100

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `ERR_ACCESS_DENIED` | Unauthorized access attempt |
| u101 | `ERR_CERTIFICATION_NOT_FOUND` | Invalid or closed certification |
| u102 | `ERR_ALREADY_ENROLLED` | Student already enrolled or certified |
| u103 | `ERR_INVALID_MILESTONE` | Invalid milestone value |
| u104 | `ERR_INSUFFICIENT_STAKE` | Credential fee must be > 0 |
| u105 | `ERR_CREDENTIAL_ISSUED` | Credential already minted |
| u106 | `ERR_NOT_CERTIFIED` | Student not yet certified |
| u107 | `ERR_INVALID_REQUIREMENTS` | Invalid certification requirements |

## Usage Examples

### Launching a Certification

```clarity
(contract-call? .skillforge launch-certification
  "Blockchain Development Fundamentals"
  "Learn Clarity smart contract development, Stacks blockchain architecture, and DApp deployment"
  u10
  u1000000
  "Blockchain")
```

### Student Journey

```clarity
;; 1. Enroll in certification
(contract-call? .skillforge enroll-certification u1)

;; 2. Complete milestones progressively
(contract-call? .skillforge complete-milestone u1 u3)
(contract-call? .skillforge complete-milestone u1 u4)
(contract-call? .skillforge complete-milestone u1 u3)

;; 3. Mint credential after completion
(contract-call? .skillforge mint-credential u1)
```

### Querying Data

```clarity
;; Check certification details
(contract-call? .skillforge get-certification u1)

;; View student progress
(contract-call? .skillforge get-student-enrollment 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u1)

;; Check completion rate
(contract-call? .skillforge get-completion-rate 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u1)

;; Verify certification status
(contract-call? .skillforge is-certified 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u1)
```

## Economic Model

1. **Program Launch**: Issuer stakes credential fee × expected students
2. **Enrollment**: Free for students (gas fees only)
3. **Milestone Completion**: Free (gas fees only)
4. **Credential Minting**: Student receives credential fee in STX

This creates an incentive for both parties:
- Issuers invest in quality programs
- Students are rewarded for completion

## Security Considerations

- **Access Control**: Only issuers can close their certifications
- **Double-Claim Prevention**: Credentials can only be minted once
- **State Validation**: All state transitions are validated
- **Atomic Operations**: Token transfers use `try!` for safe execution
- **Overflow Protection**: Using Clarity's built-in integer safety

## Testing Recommendations

1. **Basic Flow**: Launch → Enroll → Complete → Mint
2. **Edge Cases**: 
   - Attempting to enroll twice
   - Minting before certification
   - Closing active enrollments
3. **Access Control**: Non-issuer attempting to close certification
4. **Economic**: Verify proper token transfers
5. **State Management**: Check all counters and metrics update correctly

## Future Enhancements

- NFT-based credentials
- Peer review system for course quality
- Tiered performance rankings with rewards
- Cross-certification prerequisites
- Issuer reputation system
- Batch milestone completion
- Time-based expiration for certifications