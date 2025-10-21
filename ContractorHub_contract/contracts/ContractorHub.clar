
;; title: ContractorHub
;; version: 1.0.0
;; summary: Invoice protocol for construction and service contractors with lien waiver automation and progress billing
;; description: A comprehensive smart contract for managing contractor invoices, progress payments, and automated lien waivers

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_AMOUNT (err u103))
(define-constant ERR_INVALID_STATUS (err u104))
(define-constant ERR_INSUFFICIENT_FUNDS (err u105))
(define-constant ERR_PAYMENT_FAILED (err u106))
(define-constant ERR_INVALID_PERCENTAGE (err u107))
(define-constant ERR_WAIVER_REQUIRED (err u108))

;; Invoice statuses
(define-constant STATUS_DRAFT u0)
(define-constant STATUS_SUBMITTED u1)
(define-constant STATUS_APPROVED u2)
(define-constant STATUS_PARTIALLY_PAID u3)
(define-constant STATUS_PAID u4)
(define-constant STATUS_DISPUTED u5)
(define-constant STATUS_CANCELLED u6)

;; Lien waiver types
(define-constant WAIVER_UNCONDITIONAL_PARTIAL u0)
(define-constant WAIVER_CONDITIONAL_PARTIAL u1)
(define-constant WAIVER_UNCONDITIONAL_FINAL u2)
(define-constant WAIVER_CONDITIONAL_FINAL u3)

;; data vars
;;
(define-data-var invoice-nonce uint u0)
(define-data-var payment-nonce uint u0)

;; data maps
;;

;; Invoice data structure
(define-map invoices
    uint
    {
        contractor: principal,
        client: principal,
        total-amount: uint,
        paid-amount: uint,
        description: (string-ascii 256),
        status: uint,
        created-at: uint,
        due-date: uint,
        milestones-enabled: bool
    }
)

;; Progress milestones for an invoice
(define-map milestones
    { invoice-id: uint, milestone-id: uint }
    {
        description: (string-ascii 128),
        amount: uint,
        percentage: uint,
        completed: bool,
        approved: bool,
        paid: bool
    }
)

;; Track number of milestones per invoice
(define-map invoice-milestone-count
    uint
    uint
)

;; Payment records
(define-map payments
    uint
    {
        invoice-id: uint,
        payer: principal,
        amount: uint,
        milestone-id: (optional uint),
        timestamp: uint
    }
)

;; Lien waivers
(define-map lien-waivers
    { invoice-id: uint, waiver-id: uint }
    {
        waiver-type: uint,
        amount: uint,
        contractor: principal,
        client: principal,
        signed-by-contractor: bool,
        signed-at: (optional uint),
        payment-id: (optional uint)
    }
)

;; Track number of waivers per invoice
(define-map invoice-waiver-count
    uint
    uint
)

;; public functions
;;

;; Create a new invoice
(define-public (create-invoice
    (client principal)
    (total-amount uint)
    (description (string-ascii 256))
    (due-date uint)
    (milestones-enabled bool))
    (let
        (
            (invoice-id (var-get invoice-nonce))
        )
        (asserts! (> total-amount u0) ERR_INVALID_AMOUNT)
        (asserts! (> due-date block-height) ERR_INVALID_STATUS)

        (map-set invoices invoice-id
            {
                contractor: tx-sender,
                client: client,
                total-amount: total-amount,
                paid-amount: u0,
                description: description,
                status: STATUS_DRAFT,
                created-at: block-height,
                due-date: due-date,
                milestones-enabled: milestones-enabled
            }
        )

        (var-set invoice-nonce (+ invoice-id u1))
        (ok invoice-id)
    )
)

;; Add a milestone to an invoice
(define-public (add-milestone
    (invoice-id uint)
    (description (string-ascii 128))
    (percentage uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) ERR_NOT_FOUND))
            (milestone-count (default-to u0 (map-get? invoice-milestone-count invoice-id)))
            (amount (/ (* (get total-amount invoice) percentage) u100))
        )
        (asserts! (is-eq tx-sender (get contractor invoice)) ERR_UNAUTHORIZED)
        (asserts! (get milestones-enabled invoice) ERR_INVALID_STATUS)
        (asserts! (is-eq (get status invoice) STATUS_DRAFT) ERR_INVALID_STATUS)
        (asserts! (and (> percentage u0) (<= percentage u100)) ERR_INVALID_PERCENTAGE)

        (map-set milestones
            { invoice-id: invoice-id, milestone-id: milestone-count }
            {
                description: description,
                amount: amount,
                percentage: percentage,
                completed: false,
                approved: false,
                paid: false
            }
        )

        (map-set invoice-milestone-count invoice-id (+ milestone-count u1))
        (ok milestone-count)
    )
)

;; Submit invoice for approval
(define-public (submit-invoice (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get contractor invoice)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status invoice) STATUS_DRAFT) ERR_INVALID_STATUS)

        (map-set invoices invoice-id
            (merge invoice { status: STATUS_SUBMITTED })
        )
        (ok true)
    )
)

;; Approve invoice (by client)
(define-public (approve-invoice (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get client invoice)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status invoice) STATUS_SUBMITTED) ERR_INVALID_STATUS)

        (map-set invoices invoice-id
            (merge invoice { status: STATUS_APPROVED })
        )
        (ok true)
    )
)

;; Mark milestone as completed
(define-public (complete-milestone (invoice-id uint) (milestone-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) ERR_NOT_FOUND))
            (milestone (unwrap! (map-get? milestones { invoice-id: invoice-id, milestone-id: milestone-id }) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get contractor invoice)) ERR_UNAUTHORIZED)
        (asserts! (not (get completed milestone)) ERR_INVALID_STATUS)

        (map-set milestones { invoice-id: invoice-id, milestone-id: milestone-id }
            (merge milestone { completed: true })
        )
        (ok true)
    )
)

;; Approve milestone (by client)
(define-public (approve-milestone (invoice-id uint) (milestone-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) ERR_NOT_FOUND))
            (milestone (unwrap! (map-get? milestones { invoice-id: invoice-id, milestone-id: milestone-id }) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get client invoice)) ERR_UNAUTHORIZED)
        (asserts! (get completed milestone) ERR_INVALID_STATUS)
        (asserts! (not (get approved milestone)) ERR_INVALID_STATUS)

        (map-set milestones { invoice-id: invoice-id, milestone-id: milestone-id }
            (merge milestone { approved: true })
        )
        (ok true)
    )
)

;; Make a payment for an invoice or milestone
(define-public (make-payment (invoice-id uint) (amount uint) (milestone-id (optional uint)))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) ERR_NOT_FOUND))
            (payment-id (var-get payment-nonce))
            (new-paid-amount (+ (get paid-amount invoice) amount))
        )
        (asserts! (is-eq tx-sender (get client invoice)) ERR_UNAUTHORIZED)
        (asserts! (or
            (is-eq (get status invoice) STATUS_APPROVED)
            (is-eq (get status invoice) STATUS_PARTIALLY_PAID)
        ) ERR_INVALID_STATUS)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (<= new-paid-amount (get total-amount invoice)) ERR_INVALID_AMOUNT)

        ;; If milestone payment, validate milestone
        (match milestone-id
            mid
            (let
                (
                    (milestone (unwrap! (map-get? milestones { invoice-id: invoice-id, milestone-id: mid }) ERR_NOT_FOUND))
                )
                (asserts! (get approved milestone) ERR_INVALID_STATUS)
                (asserts! (not (get paid milestone)) ERR_INVALID_STATUS)
                (asserts! (is-eq amount (get amount milestone)) ERR_INVALID_AMOUNT)

                ;; Mark milestone as paid
                (map-set milestones { invoice-id: invoice-id, milestone-id: mid }
                    (merge milestone { paid: true })
                )
                true
            )
            true
        )

        ;; Transfer payment to contractor
        (unwrap! (stx-transfer? amount tx-sender (get contractor invoice)) ERR_PAYMENT_FAILED)

        ;; Record payment
        (map-set payments payment-id
            {
                invoice-id: invoice-id,
                payer: tx-sender,
                amount: amount,
                milestone-id: milestone-id,
                timestamp: block-height
            }
        )

        (var-set payment-nonce (+ payment-id u1))

        ;; Update invoice status
        (let
            (
                (new-status (if (is-eq new-paid-amount (get total-amount invoice))
                    STATUS_PAID
                    STATUS_PARTIALLY_PAID))
            )
            (map-set invoices invoice-id
                (merge invoice {
                    paid-amount: new-paid-amount,
                    status: new-status
                })
            )
        )

        (ok payment-id)
    )
)

;; Create a lien waiver
(define-public (create-lien-waiver
    (invoice-id uint)
    (waiver-type uint)
    (amount uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) ERR_NOT_FOUND))
            (waiver-count (default-to u0 (map-get? invoice-waiver-count invoice-id)))
        )
        (asserts! (is-eq tx-sender (get contractor invoice)) ERR_UNAUTHORIZED)
        (asserts! (<= waiver-type WAIVER_CONDITIONAL_FINAL) ERR_INVALID_STATUS)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (<= amount (get paid-amount invoice)) ERR_INVALID_AMOUNT)

        (map-set lien-waivers
            { invoice-id: invoice-id, waiver-id: waiver-count }
            {
                waiver-type: waiver-type,
                amount: amount,
                contractor: (get contractor invoice),
                client: (get client invoice),
                signed-by-contractor: false,
                signed-at: none,
                payment-id: none
            }
        )

        (map-set invoice-waiver-count invoice-id (+ waiver-count u1))
        (ok waiver-count)
    )
)

;; Sign a lien waiver
(define-public (sign-lien-waiver (invoice-id uint) (waiver-id uint) (payment-id (optional uint)))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) ERR_NOT_FOUND))
            (waiver (unwrap! (map-get? lien-waivers { invoice-id: invoice-id, waiver-id: waiver-id }) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get contractor invoice)) ERR_UNAUTHORIZED)
        (asserts! (not (get signed-by-contractor waiver)) ERR_INVALID_STATUS)

        ;; Validate payment if provided
        (match payment-id
            pid
            (let
                (
                    (payment (unwrap! (map-get? payments pid) ERR_NOT_FOUND))
                )
                (asserts! (is-eq (get invoice-id payment) invoice-id) ERR_INVALID_STATUS)
                true
            )
            true
        )

        (map-set lien-waivers { invoice-id: invoice-id, waiver-id: waiver-id }
            (merge waiver {
                signed-by-contractor: true,
                signed-at: (some block-height),
                payment-id: payment-id
            })
        )
        (ok true)
    )
)

;; Dispute an invoice
(define-public (dispute-invoice (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get client invoice)) ERR_UNAUTHORIZED)
        (asserts! (or
            (is-eq (get status invoice) STATUS_SUBMITTED)
            (is-eq (get status invoice) STATUS_APPROVED)
            (is-eq (get status invoice) STATUS_PARTIALLY_PAID)
        ) ERR_INVALID_STATUS)

        (map-set invoices invoice-id
            (merge invoice { status: STATUS_DISPUTED })
        )
        (ok true)
    )
)

;; Cancel an invoice
(define-public (cancel-invoice (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get contractor invoice)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get paid-amount invoice) u0) ERR_INVALID_STATUS)

        (map-set invoices invoice-id
            (merge invoice { status: STATUS_CANCELLED })
        )
        (ok true)
    )
)

;; read only functions
;;

;; Get invoice details
(define-read-only (get-invoice (invoice-id uint))
    (ok (map-get? invoices invoice-id))
)

;; Get milestone details
(define-read-only (get-milestone (invoice-id uint) (milestone-id uint))
    (ok (map-get? milestones { invoice-id: invoice-id, milestone-id: milestone-id }))
)

;; Get payment details
(define-read-only (get-payment (payment-id uint))
    (ok (map-get? payments payment-id))
)

;; Get lien waiver details
(define-read-only (get-lien-waiver (invoice-id uint) (waiver-id uint))
    (ok (map-get? lien-waivers { invoice-id: invoice-id, waiver-id: waiver-id }))
)

;; Get milestone count for an invoice
(define-read-only (get-milestone-count (invoice-id uint))
    (ok (default-to u0 (map-get? invoice-milestone-count invoice-id)))
)

;; Get waiver count for an invoice
(define-read-only (get-waiver-count (invoice-id uint))
    (ok (default-to u0 (map-get? invoice-waiver-count invoice-id)))
)

;; Get current invoice nonce
(define-read-only (get-invoice-nonce)
    (ok (var-get invoice-nonce))
)

;; Get current payment nonce
(define-read-only (get-payment-nonce)
    (ok (var-get payment-nonce))
)

;; Check if invoice is fully paid
(define-read-only (is-invoice-paid (invoice-id uint))
    (match (map-get? invoices invoice-id)
        invoice (ok (is-eq (get paid-amount invoice) (get total-amount invoice)))
        ERR_NOT_FOUND
    )
)

;; private functions
;;

