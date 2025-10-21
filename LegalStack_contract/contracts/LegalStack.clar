;; title: LegalStack
;; version: 1.0.0
;; summary: Law firm invoicing system with trust account management
;; description: A comprehensive smart contract for managing law firm operations including
;;              billable hours tracking, trust accounts, retainers, and client invoicing

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-invalid-status (err u106))
(define-constant err-client-not-found (err u107))
(define-constant err-invoice-not-found (err u108))

;; data vars
(define-data-var next-client-id uint u1)
(define-data-var next-invoice-id uint u1)
(define-data-var next-time-entry-id uint u1)

;; data maps

;; Client management
(define-map clients
  { client-id: uint }
  {
    name: (string-ascii 100),
    contact: (string-ascii 100),
    active: bool,
    created-at: uint,
    created-by: principal
  }
)

;; Trust account balances per client
(define-map trust-accounts
  { client-id: uint }
  { balance: uint }
)

;; Retainer agreements
(define-map retainers
  { client-id: uint }
  {
    amount: uint,
    remaining: uint,
    start-date: uint,
    end-date: uint,
    active: bool
  }
)

;; Time entries for billable hours
(define-map time-entries
  { entry-id: uint }
  {
    client-id: uint,
    attorney: principal,
    hours: uint, ;; stored in hundredths (e.g., 150 = 1.5 hours)
    rate: uint, ;; hourly rate in microSTX
    description: (string-ascii 500),
    date: uint,
    billed: bool,
    invoice-id: (optional uint)
  }
)

;; Invoices
(define-map invoices
  { invoice-id: uint }
  {
    client-id: uint,
    amount: uint,
    status: (string-ascii 20), ;; "pending", "paid", "cancelled"
    created-at: uint,
    created-by: principal,
    paid-at: (optional uint),
    payment-source: (string-ascii 20) ;; "trust", "retainer", "direct"
  }
)

;; Invoice line items (maps entry-id to invoice-id)
(define-map invoice-line-items
  { invoice-id: uint, entry-id: uint }
  { included: bool }
)

;; Attorney permissions
(define-map attorneys
  { attorney: principal }
  {
    active: bool,
    hourly-rate: uint,
    added-by: principal
  }
)

;; public functions

;; Client Management
(define-public (add-client (name (string-ascii 100)) (contact (string-ascii 100)))
  (let
    (
      (client-id (var-get next-client-id))
    )
    (asserts! (is-authorized) err-unauthorized)
    (map-set clients
      { client-id: client-id }
      {
        name: name,
        contact: contact,
        active: true,
        created-at: stacks-block-height,
        created-by: tx-sender
      }
    )
    ;; Initialize trust account
    (map-set trust-accounts
      { client-id: client-id }
      { balance: u0 }
    )
    (var-set next-client-id (+ client-id u1))
    (ok client-id)
  )
)

(define-public (deactivate-client (client-id uint))
  (let
    (
      (client (unwrap! (map-get? clients { client-id: client-id }) err-client-not-found))
    )
    (asserts! (is-authorized) err-unauthorized)
    (map-set clients
      { client-id: client-id }
      (merge client { active: false })
    )
    (ok true)
  )
)

;; Trust Account Management
(define-public (deposit-to-trust (client-id uint) (amount uint))
  (let
    (
      (client (unwrap! (map-get? clients { client-id: client-id }) err-client-not-found))
      (trust-account (unwrap! (map-get? trust-accounts { client-id: client-id }) err-not-found))
      (new-balance (+ (get balance trust-account) amount))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (is-authorized) err-unauthorized)
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    ;; Update trust account balance
    (map-set trust-accounts
      { client-id: client-id }
      { balance: new-balance }
    )
    (ok new-balance)
  )
)

(define-public (withdraw-from-trust (client-id uint) (amount uint) (recipient principal))
  (let
    (
      (trust-account (unwrap! (map-get? trust-accounts { client-id: client-id }) err-not-found))
      (current-balance (get balance trust-account))
    )
    (asserts! (is-owner) err-owner-only)
    (asserts! (>= current-balance amount) err-insufficient-funds)
    (asserts! (> amount u0) err-invalid-amount)
    ;; Transfer STX from contract
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    ;; Update trust account balance
    (map-set trust-accounts
      { client-id: client-id }
      { balance: (- current-balance amount) }
    )
    (ok true)
  )
)

;; Retainer Management
(define-public (create-retainer (client-id uint) (amount uint) (start-date uint) (end-date uint))
  (let
    (
      (client (unwrap! (map-get? clients { client-id: client-id }) err-client-not-found))
    )
    (asserts! (is-authorized) err-unauthorized)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (< start-date end-date) err-invalid-amount)
    ;; Transfer retainer amount to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set retainers
      { client-id: client-id }
      {
        amount: amount,
        remaining: amount,
        start-date: start-date,
        end-date: end-date,
        active: true
      }
    )
    (ok true)
  )
)

(define-public (deactivate-retainer (client-id uint))
  (let
    (
      (retainer (unwrap! (map-get? retainers { client-id: client-id }) err-not-found))
    )
    (asserts! (is-owner) err-owner-only)
    (map-set retainers
      { client-id: client-id }
      (merge retainer { active: false })
    )
    (ok true)
  )
)

;; Attorney Management
(define-public (add-attorney (attorney principal) (hourly-rate uint))
  (begin
    (asserts! (is-owner) err-owner-only)
    (asserts! (is-none (map-get? attorneys { attorney: attorney })) err-already-exists)
    (map-set attorneys
      { attorney: attorney }
      {
        active: true,
        hourly-rate: hourly-rate,
        added-by: tx-sender
      }
    )
    (ok true)
  )
)

(define-public (update-attorney-rate (attorney principal) (new-rate uint))
  (let
    (
      (attorney-data (unwrap! (map-get? attorneys { attorney: attorney }) err-not-found))
    )
    (asserts! (is-owner) err-owner-only)
    (map-set attorneys
      { attorney: attorney }
      (merge attorney-data { hourly-rate: new-rate })
    )
    (ok true)
  )
)

(define-public (deactivate-attorney (attorney principal))
  (let
    (
      (attorney-data (unwrap! (map-get? attorneys { attorney: attorney }) err-not-found))
    )
    (asserts! (is-owner) err-owner-only)
    (map-set attorneys
      { attorney: attorney }
      (merge attorney-data { active: false })
    )
    (ok true)
  )
)

;; Time Entry Management
(define-public (add-time-entry (client-id uint) (hours uint) (rate uint) (description (string-ascii 500)) (date uint))
  (let
    (
      (entry-id (var-get next-time-entry-id))
      (client (unwrap! (map-get? clients { client-id: client-id }) err-client-not-found))
    )
    (asserts! (is-authorized) err-unauthorized)
    (asserts! (> hours u0) err-invalid-amount)
    (asserts! (> rate u0) err-invalid-amount)
    (map-set time-entries
      { entry-id: entry-id }
      {
        client-id: client-id,
        attorney: tx-sender,
        hours: hours,
        rate: rate,
        description: description,
        date: date,
        billed: false,
        invoice-id: none
      }
    )
    (var-set next-time-entry-id (+ entry-id u1))
    (ok entry-id)
  )
)

;; Invoice Management
(define-public (create-invoice (client-id uint) (entry-ids (list 50 uint)))
  (let
    (
      (invoice-id (var-get next-invoice-id))
      (client (unwrap! (map-get? clients { client-id: client-id }) err-client-not-found))
      (total-amount (calculate-invoice-total entry-ids))
    )
    (asserts! (is-authorized) err-unauthorized)
    (asserts! (> total-amount u0) err-invalid-amount)
    ;; Create invoice
    (map-set invoices
      { invoice-id: invoice-id }
      {
        client-id: client-id,
        amount: total-amount,
        status: "pending",
        created-at: stacks-block-height,
        created-by: tx-sender,
        paid-at: none,
        payment-source: "direct"
      }
    )
    ;; Mark time entries as billed and link to invoice
    (mark-entries-billed entry-ids invoice-id)
    (var-set next-invoice-id (+ invoice-id u1))
    (ok invoice-id)
  )
)

(define-public (pay-invoice-from-trust (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-invoice-not-found))
      (client-id (get client-id invoice))
      (amount (get amount invoice))
      (trust-account (unwrap! (map-get? trust-accounts { client-id: client-id }) err-not-found))
      (balance (get balance trust-account))
    )
    (asserts! (is-authorized) err-unauthorized)
    (asserts! (is-eq (get status invoice) "pending") err-invalid-status)
    (asserts! (>= balance amount) err-insufficient-funds)
    ;; Update trust account
    (map-set trust-accounts
      { client-id: client-id }
      { balance: (- balance amount) }
    )
    ;; Update invoice status
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice {
        status: "paid",
        paid-at: (some stacks-block-height),
        payment-source: "trust"
      })
    )
    (ok true)
  )
)

(define-public (pay-invoice-from-retainer (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-invoice-not-found))
      (client-id (get client-id invoice))
      (amount (get amount invoice))
      (retainer (unwrap! (map-get? retainers { client-id: client-id }) err-not-found))
      (remaining (get remaining retainer))
    )
    (asserts! (is-authorized) err-unauthorized)
    (asserts! (is-eq (get status invoice) "pending") err-invalid-status)
    (asserts! (get active retainer) err-invalid-status)
    (asserts! (>= remaining amount) err-insufficient-funds)
    ;; Update retainer
    (map-set retainers
      { client-id: client-id }
      (merge retainer { remaining: (- remaining amount) })
    )
    ;; Update invoice status
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice {
        status: "paid",
        paid-at: (some stacks-block-height),
        payment-source: "retainer"
      })
    )
    (ok true)
  )
)

(define-public (pay-invoice-direct (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-invoice-not-found))
      (amount (get amount invoice))
    )
    (asserts! (is-eq (get status invoice) "pending") err-invalid-status)
    ;; Transfer payment to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    ;; Update invoice status
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice {
        status: "paid",
        paid-at: (some stacks-block-height),
        payment-source: "direct"
      })
    )
    (ok true)
  )
)

(define-public (cancel-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-invoice-not-found))
    )
    (asserts! (is-owner) err-owner-only)
    (asserts! (is-eq (get status invoice) "pending") err-invalid-status)
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice { status: "cancelled" })
    )
    (ok true)
  )
)

;; read only functions

(define-read-only (get-client (client-id uint))
  (map-get? clients { client-id: client-id })
)

(define-read-only (get-trust-balance (client-id uint))
  (map-get? trust-accounts { client-id: client-id })
)

(define-read-only (get-retainer (client-id uint))
  (map-get? retainers { client-id: client-id })
)

(define-read-only (get-time-entry (entry-id uint))
  (map-get? time-entries { entry-id: entry-id })
)

(define-read-only (get-invoice (invoice-id uint))
  (map-get? invoices { invoice-id: invoice-id })
)

(define-read-only (get-attorney (attorney principal))
  (map-get? attorneys { attorney: attorney })
)

(define-read-only (get-next-client-id)
  (var-get next-client-id)
)

(define-read-only (get-next-invoice-id)
  (var-get next-invoice-id)
)

(define-read-only (get-next-time-entry-id)
  (var-get next-time-entry-id)
)

;; private functions

(define-private (is-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-authorized)
  (or
    (is-owner)
    (is-some (map-get? attorneys { attorney: tx-sender }))
  )
)

(define-private (calculate-invoice-total (entry-ids (list 50 uint)))
  (fold calculate-entry-amount entry-ids u0)
)

(define-private (calculate-entry-amount (entry-id uint) (total uint))
  (match (map-get? time-entries { entry-id: entry-id })
    entry
      (let
        (
          (hours (get hours entry))
          (rate (get rate entry))
          (amount (/ (* hours rate) u100)) ;; divide by 100 since hours are in hundredths
        )
        (+ total amount)
      )
    total
  )
)

(define-private (mark-entries-billed (entry-ids (list 50 uint)) (invoice-id uint))
  (map mark-entry-billed entry-ids)
)

(define-private (mark-entry-billed (entry-id uint))
  (match (map-get? time-entries { entry-id: entry-id })
    entry
      (map-set time-entries
        { entry-id: entry-id }
        (merge entry {
          billed: true,
          invoice-id: (some (var-get next-invoice-id))
        })
      )
    false
  )
)
