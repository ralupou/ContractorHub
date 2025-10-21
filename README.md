# ContractorHub

ContractorHub is a smart contract protocol for construction and service contractors built on the Stacks blockchain. It provides comprehensive invoice management, progress billing with milestones, automated lien waiver generation, and secure payment processing using Clarity smart contracts.

## Overview

ContractorHub streamlines the invoicing and payment process for contractors and their clients by providing:

- Digital invoice creation and management
- Progress-based billing with customizable milestones
- Automated lien waiver generation and signing
- Transparent payment tracking
- Dispute resolution workflow
- On-chain payment verification

## Features

### Invoice Management
- Create detailed invoices with descriptions, amounts, and due dates
- Multiple invoice statuses: Draft, Submitted, Approved, Partially Paid, Paid, Disputed, Cancelled
- Client approval workflow before payments can be processed
- Invoice cancellation (only for unpaid invoices)
- Dispute mechanism for clients to challenge invoices

### Progress Billing
- Milestone-based payment tracking
- Percentage-based milestone allocation
- Milestone completion and approval workflow
- Individual milestone payment processing
- Automatic calculation of milestone amounts based on total invoice value

### Lien Waiver Automation
- Four types of lien waivers supported:
  - Unconditional Partial
  - Conditional Partial
  - Unconditional Final
  - Conditional Final
- Digital signing by contractors
- Linkage to specific payments
- Automated waiver amount validation

### Payment Processing
- Direct STX token transfers from client to contractor
- Payment tracking with timestamp and payer information
- Milestone-specific payment support
- Automatic invoice status updates upon payment
- Payment verification and validation

## Technical Specifications

### Blockchain Platform
- **Network**: Stacks Blockchain
- **Language**: Clarity
- **Version**: 1.0.0
- **Token**: STX (for payments)

### Contract Architecture

#### Data Structures

**Invoices**
- Contractor and client principals
- Total amount and paid amount tracking
- Description (256 characters max)
- Status tracking
- Created date and due date (in block height)
- Milestone enablement flag

**Milestones**
- Description (128 characters max)
- Amount and percentage allocation
- Completion, approval, and payment status flags
- Linked to parent invoice

**Payments**
- Invoice and optional milestone reference
- Payer principal and amount
- Timestamp (block height)
- Unique payment ID

**Lien Waivers**
- Waiver type designation
- Amount covered
- Contractor and client principals
- Signing status and timestamp
- Optional payment linkage

#### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR_UNAUTHORIZED | Caller not authorized for this action |
| 101 | ERR_NOT_FOUND | Requested resource not found |
| 102 | ERR_ALREADY_EXISTS | Resource already exists |
| 103 | ERR_INVALID_AMOUNT | Invalid payment or invoice amount |
| 104 | ERR_INVALID_STATUS | Invalid status for requested operation |
| 105 | ERR_INSUFFICIENT_FUNDS | Insufficient funds for payment |
| 106 | ERR_PAYMENT_FAILED | Payment transfer failed |
| 107 | ERR_INVALID_PERCENTAGE | Milestone percentage out of valid range |
| 108 | ERR_WAIVER_REQUIRED | Lien waiver required but not provided |

## Installation

### Prerequisites

- Node.js v18 or higher
- Clarinet v2.0 or higher
- Stacks Wallet (for mainnet deployment)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ContractorHub
```

2. Install dependencies:
```bash
cd ContractorHub_contract
npm install
```

3. Run tests:
```bash
npm test
```

4. Run tests with coverage:
```bash
npm run test:report
```

5. Watch mode for development:
```bash
npm run test:watch
```

## Usage Examples

### Creating an Invoice

```clarity
;; Contractor creates an invoice for $10,000 due in 1000 blocks
(contract-call? .ContractorHub create-invoice
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; client address
    u10000000000  ;; 10,000 STX (in microSTX)
    "Kitchen renovation - materials and labor"
    (+ block-height u1000)  ;; due date
    true  ;; milestones enabled
)
;; Returns: (ok u0) - invoice ID 0
```

### Adding Milestones

```clarity
;; Add a 30% completion milestone for foundation work
(contract-call? .ContractorHub add-milestone
    u0  ;; invoice-id
    "Foundation and framing complete"
    u30  ;; 30% of total
)
;; Returns: (ok u0) - milestone ID 0

;; Add a 40% milestone for completion
(contract-call? .ContractorHub add-milestone
    u0
    "Interior work and fixtures installed"
    u40
)
;; Returns: (ok u1) - milestone ID 1

;; Add final 30% milestone
(contract-call? .ContractorHub add-milestone
    u0
    "Final inspection and cleanup"
    u30
)
;; Returns: (ok u2) - milestone ID 2
```

### Invoice Workflow

```clarity
;; Step 1: Contractor submits invoice
(contract-call? .ContractorHub submit-invoice u0)

;; Step 2: Client approves invoice
(contract-call? .ContractorHub approve-invoice u0)

;; Step 3: Contractor marks milestone as complete
(contract-call? .ContractorHub complete-milestone u0 u0)

;; Step 4: Client approves completed milestone
(contract-call? .ContractorHub approve-milestone u0 u0)

;; Step 5: Client makes payment for milestone
(contract-call? .ContractorHub make-payment
    u0  ;; invoice-id
    u3000000000  ;; 3,000 STX for 30% milestone
    (some u0)  ;; milestone-id
)
```

### Creating and Signing Lien Waivers

```clarity
;; Contractor creates a conditional partial lien waiver
(contract-call? .ContractorHub create-lien-waiver
    u0  ;; invoice-id
    u1  ;; WAIVER_CONDITIONAL_PARTIAL
    u3000000000  ;; waiver amount (matches payment)
)
;; Returns: (ok u0) - waiver ID 0

;; Contractor signs the lien waiver after receiving payment
(contract-call? .ContractorHub sign-lien-waiver
    u0  ;; invoice-id
    u0  ;; waiver-id
    (some u0)  ;; payment-id
)
```

### Querying Invoice Information

```clarity
;; Get invoice details
(contract-call? .ContractorHub get-invoice u0)

;; Get milestone information
(contract-call? .ContractorHub get-milestone u0 u0)

;; Get payment details
(contract-call? .ContractorHub get-payment u0)

;; Get lien waiver
(contract-call? .ContractorHub get-lien-waiver u0 u0)

;; Check if invoice is fully paid
(contract-call? .ContractorHub is-invoice-paid u0)

;; Get milestone count
(contract-call? .ContractorHub get-milestone-count u0)
```

### Dispute Resolution

```clarity
;; Client disputes an invoice
(contract-call? .ContractorHub dispute-invoice u0)
;; Status changes to STATUS_DISPUTED (u5)
```

### Cancelling an Invoice

```clarity
;; Contractor cancels unpaid invoice
(contract-call? .ContractorHub cancel-invoice u0)
;; Only allowed if paid-amount is 0
```

## Contract Functions Documentation

### Public Functions

#### create-invoice
Creates a new invoice with specified parameters.

**Parameters:**
- `client` (principal): Client's Stacks address
- `total-amount` (uint): Total invoice amount in microSTX
- `description` (string-ascii 256): Invoice description
- `due-date` (uint): Due date in block height
- `milestones-enabled` (bool): Enable milestone-based payments

**Returns:** `(ok invoice-id)` or error

**Authorization:** Any principal (becomes contractor)

---

#### add-milestone
Adds a milestone to an invoice with milestone support enabled.

**Parameters:**
- `invoice-id` (uint): Target invoice ID
- `description` (string-ascii 128): Milestone description
- `percentage` (uint): Percentage of total (1-100)

**Returns:** `(ok milestone-id)` or error

**Authorization:** Invoice contractor only

**Requirements:**
- Invoice must have milestones enabled
- Invoice must be in DRAFT status
- Percentage must be between 1 and 100

---

#### submit-invoice
Submits an invoice for client approval.

**Parameters:**
- `invoice-id` (uint): Invoice to submit

**Returns:** `(ok true)` or error

**Authorization:** Invoice contractor only

**Requirements:** Invoice must be in DRAFT status

---

#### approve-invoice
Approves a submitted invoice, enabling payments.

**Parameters:**
- `invoice-id` (uint): Invoice to approve

**Returns:** `(ok true)` or error

**Authorization:** Invoice client only

**Requirements:** Invoice must be in SUBMITTED status

---

#### complete-milestone
Marks a milestone as completed by the contractor.

**Parameters:**
- `invoice-id` (uint): Parent invoice ID
- `milestone-id` (uint): Milestone to mark complete

**Returns:** `(ok true)` or error

**Authorization:** Invoice contractor only

**Requirements:** Milestone must not already be completed

---

#### approve-milestone
Approves a completed milestone, enabling payment.

**Parameters:**
- `invoice-id` (uint): Parent invoice ID
- `milestone-id` (uint): Milestone to approve

**Returns:** `(ok true)` or error

**Authorization:** Invoice client only

**Requirements:**
- Milestone must be completed
- Milestone must not already be approved

---

#### make-payment
Processes a payment for an invoice or specific milestone.

**Parameters:**
- `invoice-id` (uint): Invoice to pay
- `amount` (uint): Payment amount in microSTX
- `milestone-id` (optional uint): Specific milestone (if applicable)

**Returns:** `(ok payment-id)` or error

**Authorization:** Invoice client only

**Requirements:**
- Invoice must be APPROVED or PARTIALLY_PAID
- Amount must be greater than 0
- Total paid cannot exceed invoice total
- If milestone payment: milestone must be approved and not paid, amount must match exactly

**Effects:**
- Transfers STX from client to contractor
- Updates invoice paid amount and status
- Marks milestone as paid (if applicable)
- Creates payment record

---

#### create-lien-waiver
Creates a lien waiver for an invoice.

**Parameters:**
- `invoice-id` (uint): Associated invoice
- `waiver-type` (uint): Type (0-3)
- `amount` (uint): Waiver amount in microSTX

**Returns:** `(ok waiver-id)` or error

**Authorization:** Invoice contractor only

**Requirements:**
- Valid waiver type (0-3)
- Amount must be greater than 0
- Amount cannot exceed paid amount

---

#### sign-lien-waiver
Signs a lien waiver as the contractor.

**Parameters:**
- `invoice-id` (uint): Parent invoice ID
- `waiver-id` (uint): Waiver to sign
- `payment-id` (optional uint): Associated payment

**Returns:** `(ok true)` or error

**Authorization:** Invoice contractor only

**Requirements:**
- Waiver must not already be signed
- If payment ID provided, must match invoice

---

#### dispute-invoice
Marks an invoice as disputed by the client.

**Parameters:**
- `invoice-id` (uint): Invoice to dispute

**Returns:** `(ok true)` or error

**Authorization:** Invoice client only

**Requirements:** Invoice must be SUBMITTED, APPROVED, or PARTIALLY_PAID

---

#### cancel-invoice
Cancels an invoice (contractor only, before any payments).

**Parameters:**
- `invoice-id` (uint): Invoice to cancel

**Returns:** `(ok true)` or error

**Authorization:** Invoice contractor only

**Requirements:** Invoice must have zero paid amount

---

### Read-Only Functions

#### get-invoice
Retrieves invoice details.

**Parameters:**
- `invoice-id` (uint): Invoice ID to query

**Returns:** `(ok (some invoice-data))` or `(ok none)`

---

#### get-milestone
Retrieves milestone details.

**Parameters:**
- `invoice-id` (uint): Parent invoice ID
- `milestone-id` (uint): Milestone ID

**Returns:** `(ok (some milestone-data))` or `(ok none)`

---

#### get-payment
Retrieves payment details.

**Parameters:**
- `payment-id` (uint): Payment ID to query

**Returns:** `(ok (some payment-data))` or `(ok none)`

---

#### get-lien-waiver
Retrieves lien waiver details.

**Parameters:**
- `invoice-id` (uint): Parent invoice ID
- `waiver-id` (uint): Waiver ID

**Returns:** `(ok (some waiver-data))` or `(ok none)`

---

#### get-milestone-count
Returns the number of milestones for an invoice.

**Parameters:**
- `invoice-id` (uint): Invoice ID

**Returns:** `(ok count)`

---

#### get-waiver-count
Returns the number of waivers for an invoice.

**Parameters:**
- `invoice-id` (uint): Invoice ID

**Returns:** `(ok count)`

---

#### get-invoice-nonce
Returns the next invoice ID that will be created.

**Returns:** `(ok nonce)`

---

#### get-payment-nonce
Returns the next payment ID that will be created.

**Returns:** `(ok nonce)`

---

#### is-invoice-paid
Checks if an invoice is fully paid.

**Parameters:**
- `invoice-id` (uint): Invoice ID to check

**Returns:** `(ok true/false)` or error if not found

---

## Deployment Guide

### Testnet Deployment

1. Configure Clarinet.toml with testnet settings:
```toml
[network]
name = "testnet"
```

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify deployment:
```bash
clarinet console --testnet
```

### Mainnet Deployment

1. Ensure comprehensive testing is complete
2. Audit the contract for security vulnerabilities
3. Configure mainnet deployment:
```toml
[network]
name = "mainnet"
```

4. Deploy with appropriate gas fees:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

5. Verify contract deployment on Stacks Explorer

### Post-Deployment

1. Document the deployed contract address
2. Create frontend integration pointing to the contract
3. Set up monitoring for contract events
4. Prepare user documentation and guides

## Security Notes

### Access Control
- **Contractor Actions**: Only the invoice creator (contractor) can submit invoices, add milestones, complete milestones, create waivers, sign waivers, and cancel unpaid invoices
- **Client Actions**: Only the designated client can approve invoices, approve milestones, make payments, and dispute invoices
- **Immutable Parties**: Once created, contractor and client principals cannot be changed

### Payment Security
- All payments use the native `stx-transfer?` function with built-in validation
- Payment amounts are validated against invoice totals and milestone amounts
- Overpayment is prevented by checking total paid vs. total amount
- Failed transfers return appropriate error codes

### State Management
- Invoice status transitions are enforced (e.g., cannot approve a draft invoice)
- Milestone payments require explicit approval workflow
- Double-spending prevented through status checks
- Atomic operations ensure data consistency

### Known Limitations
- No refund mechanism built into the contract
- Dispute resolution requires off-chain coordination
- Milestone percentages must be managed by contractor (no automatic 100% validation)
- Block height used for timestamps (approximate time)
- No escrow functionality for conditional payments

### Best Practices

1. **Invoice Creation**
   - Verify client address before creating invoice
   - Ensure due date is reasonable and in the future
   - Use clear, detailed descriptions
   - Plan milestone percentages to total 100%

2. **Payment Processing**
   - Always verify invoice approval status before attempting payment
   - Confirm milestone amounts match expected values
   - Keep records of payment IDs for lien waiver linkage
   - Monitor contract balance and transaction confirmations

3. **Lien Waivers**
   - Create waivers promptly after receiving payments
   - Sign waivers only after payment confirmation
   - Link waivers to specific payment IDs for auditability
   - Use appropriate waiver types (conditional vs. unconditional)

4. **Dispute Management**
   - Attempt off-chain resolution before disputing
   - Document dispute reasons externally
   - Be aware that disputes freeze the invoice workflow
   - Consider cancellation and re-creation for disputed invoices

## Testing

The contract includes comprehensive test coverage using Vitest and Clarinet SDK.

### Running Tests

```bash
# Run all tests
npm test

# Run with coverage report
npm run test:report

# Watch mode for development
npm run test:watch
```

### Test Categories

- Invoice creation and management
- Milestone workflow
- Payment processing
- Lien waiver generation and signing
- Access control validation
- Error handling
- Edge cases and boundary conditions

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with clear description

## License

ISC

## Support

For issues, questions, or contributions, please open an issue on the project repository.

## Version History

### v1.0.0
- Initial release
- Invoice creation and management
- Progress billing with milestones
- Lien waiver automation
- Payment processing
- Dispute and cancellation workflows
