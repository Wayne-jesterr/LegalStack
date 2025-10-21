# LegalStack

A comprehensive smart contract system for law firm operations built on the Stacks blockchain. LegalStack provides complete invoicing capabilities with integrated trust account management, billable hours tracking, and retainer handling.

## Overview

LegalStack enables law firms to manage their billing operations on-chain with full transparency and auditability. The system handles the complete lifecycle of legal billing from time tracking to payment processing, while maintaining separate trust accounts and retainer agreements for each client.

## Features

### Client Management
- Add and manage client profiles with contact information
- Track client creation timestamp and responsible attorney
- Activate/deactivate client accounts
- Automatic trust account initialization for each client

### Trust Account Management
- Dedicated trust accounts for each client
- Deposit funds to client trust accounts
- Withdraw funds with owner authorization
- Real-time balance tracking
- STX-based transactions with full transparency

### Retainer Agreements
- Create retainer agreements with defined start and end dates
- Track remaining retainer balances
- Automatic deduction when invoices are paid from retainer
- Activate/deactivate retainer agreements
- Date-based retainer validity

### Billable Hours Tracking
- Record time entries with detailed descriptions
- Support for fractional hours (stored in hundredths)
- Associate entries with specific clients and attorneys
- Custom hourly rates per time entry
- Track billing status for each entry
- Link time entries to invoices

### Attorney Management
- Add attorneys to the system with specific hourly rates
- Update attorney billing rates
- Activate/deactivate attorney accounts
- Permission-based access control
- Track which attorney added each entry

### Invoice Management
- Create invoices from multiple time entries (up to 50 per invoice)
- Automatic invoice total calculation
- Three payment methods:
  - Trust account payment
  - Retainer payment
  - Direct STX payment
- Invoice status tracking (pending, paid, cancelled)
- Payment timestamp recording
- Payment source tracking

## Technical Specifications

### Blockchain
- **Platform**: Stacks Blockchain
- **Language**: Clarity 3
- **Currency**: STX (microSTX for precision)

### Data Structures

#### Clients
```clarity
{
  name: string-ascii (max 100 chars),
  contact: string-ascii (max 100 chars),
  active: bool,
  created-at: uint,
  created-by: principal
}
```

#### Trust Accounts
```clarity
{
  balance: uint (in microSTX)
}
```

#### Retainers
```clarity
{
  amount: uint,
  remaining: uint,
  start-date: uint,
  end-date: uint,
  active: bool
}
```

#### Time Entries
```clarity
{
  client-id: uint,
  attorney: principal,
  hours: uint (in hundredths),
  rate: uint (microSTX per hour),
  description: string-ascii (max 500 chars),
  date: uint,
  billed: bool,
  invoice-id: optional uint
}
```

#### Invoices
```clarity
{
  client-id: uint,
  amount: uint,
  status: string-ascii (pending/paid/cancelled),
  created-at: uint,
  created-by: principal,
  paid-at: optional uint,
  payment-source: string-ascii (trust/retainer/direct)
}
```

#### Attorneys
```clarity
{
  active: bool,
  hourly-rate: uint,
  added-by: principal
}
```

### Error Codes
- `u100` - Owner only operation
- `u101` - Resource not found
- `u102` - Unauthorized access
- `u103` - Resource already exists
- `u104` - Insufficient funds
- `u105` - Invalid amount
- `u106` - Invalid status
- `u107` - Client not found
- `u108` - Invoice not found

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for deployment
- Node.js (optional, for testing frameworks)

### Setup
1. Clone the repository:
```bash
git clone <repository-url>
cd LegalStack
```

2. Navigate to the contract directory:
```bash
cd LegalStack_contract
```

3. Check the contract:
```bash
clarinet check
```

4. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Adding a Client
```clarity
(contract-call? .LegalStack add-client "Acme Corp" "john@acme.com")
;; Returns: (ok u1) - client ID
```

### Depositing to Trust Account
```clarity
(contract-call? .LegalStack deposit-to-trust u1 u1000000)
;; Deposits 1 STX to client 1's trust account
```

### Creating a Retainer
```clarity
(contract-call? .LegalStack create-retainer
  u1           ;; client-id
  u5000000     ;; 5 STX
  u1000        ;; start-date (block height)
  u2000)       ;; end-date (block height)
```

### Adding an Attorney
```clarity
(contract-call? .LegalStack add-attorney
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  u300000)     ;; 0.3 STX per hour
```

### Recording Billable Time
```clarity
(contract-call? .LegalStack add-time-entry
  u1                    ;; client-id
  u150                  ;; 1.5 hours (in hundredths)
  u300000               ;; rate (microSTX per hour)
  "Contract review"     ;; description
  u1050)                ;; date (block height)
;; Returns: (ok u1) - entry ID
```

### Creating an Invoice
```clarity
(contract-call? .LegalStack create-invoice
  u1                    ;; client-id
  (list u1 u2 u3))      ;; time entry IDs
;; Returns: (ok u1) - invoice ID
```

### Paying from Trust Account
```clarity
(contract-call? .LegalStack pay-invoice-from-trust u1)
;; Pays invoice 1 from client's trust account
```

### Paying from Retainer
```clarity
(contract-call? .LegalStack pay-invoice-from-retainer u1)
;; Pays invoice 1 from client's retainer
```

### Paying Directly
```clarity
(contract-call? .LegalStack pay-invoice-direct u1)
;; Client pays invoice 1 directly with STX transfer
```

## Contract Functions Documentation

### Public Functions

#### Client Management
- `add-client(name, contact)` - Register a new client (authorized users only)
- `deactivate-client(client-id)` - Deactivate a client account (authorized users only)

#### Trust Account Functions
- `deposit-to-trust(client-id, amount)` - Deposit STX to client trust account (authorized users only)
- `withdraw-from-trust(client-id, amount, recipient)` - Withdraw from trust account (owner only)

#### Retainer Functions
- `create-retainer(client-id, amount, start-date, end-date)` - Create retainer agreement (authorized users only)
- `deactivate-retainer(client-id)` - Deactivate retainer (owner only)

#### Attorney Functions
- `add-attorney(attorney, hourly-rate)` - Add attorney to system (owner only)
- `update-attorney-rate(attorney, new-rate)` - Update attorney hourly rate (owner only)
- `deactivate-attorney(attorney)` - Deactivate attorney account (owner only)

#### Time Entry Functions
- `add-time-entry(client-id, hours, rate, description, date)` - Record billable time (authorized users only)

#### Invoice Functions
- `create-invoice(client-id, entry-ids)` - Create invoice from time entries (authorized users only)
- `pay-invoice-from-trust(invoice-id)` - Pay invoice using trust account funds (authorized users only)
- `pay-invoice-from-retainer(invoice-id)` - Pay invoice using retainer funds (authorized users only)
- `pay-invoice-direct(invoice-id)` - Pay invoice with direct STX transfer (anyone)
- `cancel-invoice(invoice-id)` - Cancel a pending invoice (owner only)

### Read-Only Functions
- `get-client(client-id)` - Retrieve client information
- `get-trust-balance(client-id)` - Get client trust account balance
- `get-retainer(client-id)` - Get client retainer details
- `get-time-entry(entry-id)` - Get time entry details
- `get-invoice(invoice-id)` - Get invoice details
- `get-attorney(attorney)` - Get attorney information
- `get-next-client-id()` - Get next available client ID
- `get-next-invoice-id()` - Get next available invoice ID
- `get-next-time-entry-id()` - Get next available time entry ID

## Deployment Guide

### Testnet Deployment

1. Configure your deployment settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Review and update `settings/Mainnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the generated plan carefully

4. Deploy to mainnet:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

**Warning**: Mainnet deployments are permanent and irreversible. Thoroughly test on testnet first.

## Security Considerations

### Access Control
- **Contract Owner**: Has full administrative privileges including attorney management, trust withdrawals, and invoice cancellation
- **Authorized Users**: Contract owner and active attorneys can perform most operations
- **Public Access**: Anyone can pay invoices directly

### Trust Account Security
- Only the contract owner can withdraw from trust accounts
- All deposits and withdrawals are recorded on-chain
- Trust account balances are checked before withdrawal operations
- Automatic balance updates prevent double-spending

### Payment Security
- Invoice amounts are validated before payment
- Trust account and retainer balances verified before deduction
- Only pending invoices can be paid
- Payment sources are permanently recorded
- Direct payments require STX transfer to contract

### Best Practices
1. **Multi-sig Recommendation**: Consider using a multi-signature wallet as the contract owner
2. **Regular Audits**: Review trust account balances and transaction history regularly
3. **Attorney Permissions**: Only add trusted attorneys with active status
4. **Retainer Monitoring**: Track retainer end dates and remaining balances
5. **Invoice Verification**: Verify time entries before creating invoices
6. **Client Deactivation**: Deactivate clients only after settling all balances

### Known Limitations
- Maximum 50 time entries per invoice
- String fields have character limits (100 for names/contact, 500 for descriptions)
- Hours must be specified in hundredths (150 = 1.5 hours)
- Block heights used for dates instead of timestamps
- No partial retainer refunds (must deactivate entire retainer)

## Data Privacy
All data stored on-chain is publicly visible. Consider the following:
- Client names and contact information are visible to all blockchain observers
- Time entry descriptions are public
- Invoice amounts and payment sources are transparent
- For sensitive information, store only identifiers on-chain and maintain private databases off-chain

## Version
**Current Version**: 1.0.0

## License
[Specify your license here]

## Support
For issues, questions, or contributions, please [specify contact method or repository issues page].

## Acknowledgments
Built with Clarity for the Stacks blockchain ecosystem.
