# Government Grants Smart Contract

### GovGrants - Transparent Grant Distribution

A Clarity smart contract for managing the complete lifecycle of government grants on the Stacks blockchain. This contract enables authorized government agencies to create grant programs, allows applicants to submit proposals, and provides a committee-based review system for approving and disbursing funds.

## Features

- **Grant Program Management**: Government agencies can create and manage grant programs with specified funding amounts
- **Application System**: Applicants can submit proposals with funding requests and document hashes
- **Committee Review Process**: Authorized committee members can review and approve/reject applications
- **Automatic Fund Disbursement**: Approved applications automatically receive STX transfers
- **Comprehensive Security**: Input validation, authorization checks, and error handling throughout

## Contract Architecture

### Data Structures

#### Grant Programs Map
```clarity
grant-programs: uint -> {
  id: uint,
  title: string-utf8 256,
  agency: principal,
  total-funding: uint,
  remaining-funding: uint,
  is-active: bool
}
```

#### Applications Map
```clarity
applications: {grant-id: uint, applicant: principal} -> {
  grant-id: uint,
  applicant: principal,
  proposal-hash: buff 64,
  requested-amount: uint,
  status: string-ascii 10  // "pending", "approved", "rejected"
}
```

#### Review Committee Map
```clarity
review-committee: principal -> bool
```

## Functions

### Public Functions

#### Administrative Functions

**`initialize-committee()`**
- Initializes the contract by adding the contract owner to the review committee
- **Authorization**: Contract owner only
- **Returns**: `(ok true)` on success

**`add-committee-member(member: principal)`**
- Adds a new member to the review committee
- **Authorization**: Contract owner only
- **Parameters**:
  - `member`: Principal address of the new committee member
- **Returns**: `(ok true)` on success

#### Grant Management

**`create-grant-program(title: string-utf8 256, total-funding: uint)`**
- Creates a new grant program with specified funding
- **Authorization**: Any principal with sufficient STX balance
- **Parameters**:
  - `title`: Grant program title (1-256 characters)
  - `total-funding`: Total STX amount to allocate (transfers to contract)
- **Returns**: `(ok grant-id)` with the new grant ID
- **Validations**:
  - Title must be 1-256 characters
  - Funding amount must be positive and ≤ 1 trillion microSTX
  - Sender must have sufficient STX balance

**`submit-application(grant-id: uint, proposal-hash: buff 64, requested-amount: uint)`**
- Submits an application for a specific grant program
- **Authorization**: Any principal (one application per grant per principal)
- **Parameters**:
  - `grant-id`: ID of the target grant program
  - `proposal-hash`: 64-byte hash of the detailed proposal document
  - `requested-amount`: Amount of STX requested
- **Returns**: `(ok true)` on success
- **Validations**:
  - Grant must exist and be active
  - Applicant cannot have existing application for the same grant
  - Requested amount must be valid (positive, within bounds)
  - Proposal hash must not be empty

**`review-application(grant-id: uint, applicant: principal, approve: bool)`**
- Reviews and approves/rejects a grant application
- **Authorization**: Review committee members only
- **Parameters**:
  - `grant-id`: ID of the grant program
  - `applicant`: Principal address of the applicant
  - `approve`: Boolean indicating approval (true) or rejection (false)
- **Returns**: `(ok "Application approved and funds disbursed.")` or `(ok "Application rejected.")`
- **Effects**:
  - If approved: Updates application status, transfers funds to applicant, updates remaining funding
  - If rejected: Updates application status only
- **Validations**:
  - Application must exist and be in "pending" status
  - For approvals: Sufficient funds must remain in grant program
  - Applicant principal must be valid

### Read-Only Functions

**`get-grant-details(grant-id: uint)`**
- Retrieves complete details of a grant program
- **Returns**: Grant program data or `none` if not found

**`get-application-details(grant-id: uint, applicant: principal)`**
- Retrieves details of a specific application
- **Returns**: Application data or `none` if not found

**`is-committee-member-query(member: principal)`**
- Checks if a principal is a committee member
- **Returns**: `true` if member, `false` otherwise

**`get-grant-count()`**
- Returns the current number of grant programs created
- **Returns**: Current grant count as uint

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 200 | `ERR-NOT-AUTHORIZED` | Caller lacks required authorization |
| 201 | `ERR-GRANT-NOT-FOUND` | Specified grant program doesn't exist |
| 202 | `ERR-APPLICATION-NOT-FOUND` | Specified application doesn't exist |
| 203 | `ERR-ALREADY-APPLIED` | Applicant has already applied to this grant |
| 204 | `ERR-GRANT-NOT-ACTIVE` | Grant program is not currently active |
| 205 | `ERR-INSUFFICIENT-FUNDS` | Insufficient funds for operation |
| 206 | `ERR-INVALID-STATUS` | Invalid application status |
| 207 | `ERR-ALREADY-REVIEWED` | Application has already been reviewed |
| 208 | `ERR-INVALID-INPUT` | Invalid input parameter provided |
| 209 | `ERR-INVALID-AMOUNT` | Invalid amount (zero, negative, or too large) |

## Usage Examples

### 1. Setting Up the Contract

```clarity
;; Initialize the committee (contract owner becomes first member)
(contract-call? .gov-grants initialize-committee)

;; Add additional committee members
(contract-call? .gov-grants add-committee-member 'ST2REHHS5J3EQXB479KC3TGSRWX9J1ZQHK9JY8WZX)
```

### 2. Creating a Grant Program

```clarity
;; Create a research grant with 1000 STX funding
(contract-call? .gov-grants create-grant-program 
  u"Climate Research Initiative 2024" 
  u1000000000) ;; 1000 STX in microSTX
```

### 3. Submitting an Application

```clarity
;; Submit application with proposal hash and requested amount
(contract-call? .gov-grants submit-application 
  u1 ;; grant-id
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef ;; proposal hash
  u500000000) ;; 500 STX requested
```

### 4. Reviewing Applications

```clarity
;; Approve an application (committee member only)
(contract-call? .gov-grants review-application 
  u1 ;; grant-id
  'ST1HJHS5J3EQXB479KC3TGSRWX9J1ZQHK9JY8ABC ;; applicant
  true) ;; approve

;; Reject an application
(contract-call? .gov-grants review-application 
  u1 ;; grant-id
  'ST1HJHS5J3EQXB479KC3TGSRWX9J1ZQHK9JY8ABC ;; applicant
  false) ;; reject
```

### 5. Querying Information

```clarity
;; Get grant program details
(contract-call? .gov-grants get-grant-details u1)

;; Get application status
(contract-call? .gov-grants get-application-details 
  u1 'ST1HJHS5J3EQXB479KC3TGSRWX9J1ZQHK9JY8ABC)

;; Check committee membership
(contract-call? .gov-grants is-committee-member-query 
  'ST2REHHS5J3EQXB479KC3TGSRWX9J1ZQHK9JY8WZX)
```

## Security Features

### Input Validation
- All user inputs are validated before processing
- Amount bounds prevent overflow attacks
- Principal validation prevents invalid addresses
- String length validation ensures data integrity

### Authorization Controls
- Contract owner controls committee membership
- Committee members required for application reviews
- Grant creators must have sufficient funds

### Fund Safety
- STX transfers use `try!` for proper error handling
- Funds are held in contract escrow until disbursement
- Remaining funding tracking prevents over-allocation

## Development and Testing

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) 0.31.1 or later
- Stacks blockchain testnet access

### Running Tests
```bash
# Check contract syntax and analysis
clarinet check

# Run integration tests
clarinet test

# Deploy to testnet
clarinet deploy --testnet
```

### Contract Compatibility
- Compatible with Clarinet 0.31.1
- Uses standard Clarity language features
- No external dependencies or experimental features

## Contributing

When contributing to this contract:

1. Maintain input validation for all public functions
2. Use descriptive error messages and appropriate error codes
3. Add comprehensive tests for new functionality
4. Follow existing code style and documentation patterns
5. Ensure all changes pass `clarinet check` without warnings

## License

This smart contract is provided as-is for educational and governmental use. Please review and audit thoroughly before deployment in production environments.

## Support

For questions or issues:
1. Review the error codes and function documentation above
2. Check the contract source code for implementation details
3. Test thoroughly on Stacks testnet before mainnet deployment

---

**Note**: This contract handles real STX transfers. Always test thoroughly on testnet and consider professional security audits before mainnet deployment.