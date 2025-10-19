;; title: RealEstateEscrow
;; version: 1.0.0
;; summary: Multi-signature wallet for real estate transactions
;; description: This contract manages property transactions requiring consensus from buyer, seller, and escrow agent

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ESCROW-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-SIGNED (err u102))
(define-constant ERR-ESCROW-ALREADY-COMPLETED (err u103))
(define-constant ERR-ESCROW-ALREADY-CANCELLED (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-TRANSFER-FAILED (err u106))
(define-constant ERR-INVALID-AMOUNT (err u107))
(define-constant ERR-INVALID-PARTY (err u108))

;; Data variables
(define-data-var escrow-nonce uint u0)

;; Data maps
(define-map escrows
    uint
    {
        buyer: principal,
        seller: principal,
        escrow-agent: principal,
        amount: uint,
        property-id: (string-ascii 100),
        buyer-signed: bool,
        seller-signed: bool,
        agent-signed: bool,
        status: (string-ascii 20),
        created-at: uint
    }
)

;; Read-only functions

;; Get escrow details by ID
(define-read-only (get-escrow (escrow-id uint))
    (map-get? escrows escrow-id)
)

;; Get current escrow nonce
(define-read-only (get-escrow-nonce)
    (ok (var-get escrow-nonce))
)

;; Check if all parties have signed
(define-read-only (is-fully-signed (escrow-id uint))
    (match (map-get? escrows escrow-id)
        escrow-data (ok (and
            (get buyer-signed escrow-data)
            (get seller-signed escrow-data)
            (get agent-signed escrow-data)
        ))
        (ok false)
    )
)

;; Get signature status for an escrow
(define-read-only (get-signature-status (escrow-id uint))
    (match (map-get? escrows escrow-id)
        escrow-data (ok {
            buyer-signed: (get buyer-signed escrow-data),
            seller-signed: (get seller-signed escrow-data),
            agent-signed: (get agent-signed escrow-data)
        })
        ERR-ESCROW-NOT-FOUND
    )
)

;; Private functions

;; Check if caller is a party in the escrow
(define-private (is-party-in-escrow (escrow-id uint) (caller principal))
    (match (map-get? escrows escrow-id)
        escrow-data (or
            (is-eq caller (get buyer escrow-data))
            (is-eq caller (get seller escrow-data))
            (is-eq caller (get escrow-agent escrow-data))
        )
        false
    )
)

;; Public functions

;; Create a new escrow
(define-public (create-escrow
    (buyer principal)
    (seller principal)
    (escrow-agent principal)
    (amount uint)
    (property-id (string-ascii 100))
)
    (let
        (
            (escrow-id (var-get escrow-nonce))
        )
        ;; Validate inputs
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (not (is-eq buyer seller)) ERR-INVALID-PARTY)
        (asserts! (not (is-eq buyer escrow-agent)) ERR-INVALID-PARTY)
        (asserts! (not (is-eq seller escrow-agent)) ERR-INVALID-PARTY)

        ;; Transfer funds from buyer to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Create escrow record
        (map-set escrows escrow-id {
            buyer: buyer,
            seller: seller,
            escrow-agent: escrow-agent,
            amount: amount,
            property-id: property-id,
            buyer-signed: false,
            seller-signed: false,
            agent-signed: false,
            status: "pending",
            created-at: stacks-block-height
        })

        ;; Increment nonce
        (var-set escrow-nonce (+ escrow-id u1))

        (ok escrow-id)
    )
)

;; Sign escrow as buyer
(define-public (buyer-sign (escrow-id uint))
    (let
        (
            (escrow-data (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND))
        )
        ;; Validate caller is the buyer
        (asserts! (is-eq tx-sender (get buyer escrow-data)) ERR-NOT-AUTHORIZED)

        ;; Check escrow status
        (asserts! (is-eq (get status escrow-data) "pending") ERR-ESCROW-ALREADY-COMPLETED)

        ;; Check not already signed
        (asserts! (not (get buyer-signed escrow-data)) ERR-ALREADY-SIGNED)

        ;; Update signature
        (map-set escrows escrow-id (merge escrow-data { buyer-signed: true }))

        ;; Check if all signed and execute if true
        (if (and (get seller-signed escrow-data) (get agent-signed escrow-data))
            (execute-escrow escrow-id)
            (ok true)
        )
    )
)

;; Sign escrow as seller
(define-public (seller-sign (escrow-id uint))
    (let
        (
            (escrow-data (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND))
        )
        ;; Validate caller is the seller
        (asserts! (is-eq tx-sender (get seller escrow-data)) ERR-NOT-AUTHORIZED)

        ;; Check escrow status
        (asserts! (is-eq (get status escrow-data) "pending") ERR-ESCROW-ALREADY-COMPLETED)

        ;; Check not already signed
        (asserts! (not (get seller-signed escrow-data)) ERR-ALREADY-SIGNED)

        ;; Update signature
        (map-set escrows escrow-id (merge escrow-data { seller-signed: true }))

        ;; Check if all signed and execute if true
        (if (and (get buyer-signed escrow-data) (get agent-signed escrow-data))
            (execute-escrow escrow-id)
            (ok true)
        )
    )
)

;; Sign escrow as escrow agent
(define-public (agent-sign (escrow-id uint))
    (let
        (
            (escrow-data (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND))
        )
        ;; Validate caller is the escrow agent
        (asserts! (is-eq tx-sender (get escrow-agent escrow-data)) ERR-NOT-AUTHORIZED)

        ;; Check escrow status
        (asserts! (is-eq (get status escrow-data) "pending") ERR-ESCROW-ALREADY-COMPLETED)

        ;; Check not already signed
        (asserts! (not (get agent-signed escrow-data)) ERR-ALREADY-SIGNED)

        ;; Update signature
        (map-set escrows escrow-id (merge escrow-data { agent-signed: true }))

        ;; Check if all signed and execute if true
        (if (and (get buyer-signed escrow-data) (get seller-signed escrow-data))
            (execute-escrow escrow-id)
            (ok true)
        )
    )
)

;; Execute escrow when all parties have signed
(define-private (execute-escrow (escrow-id uint))
    (let
        (
            (escrow-data (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND))
        )
        ;; Transfer funds from contract to seller
        (try! (as-contract (stx-transfer?
            (get amount escrow-data)
            tx-sender
            (get seller escrow-data)
        )))

        ;; Update status to completed
        (map-set escrows escrow-id (merge escrow-data { status: "completed" }))

        (ok true)
    )
)

;; Cancel escrow (requires all three parties to agree)
(define-public (cancel-escrow (escrow-id uint))
    (let
        (
            (escrow-data (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND))
        )
        ;; Check caller is a party
        (asserts! (is-party-in-escrow escrow-id tx-sender) ERR-NOT-AUTHORIZED)

        ;; Check escrow status
        (asserts! (is-eq (get status escrow-data) "pending") ERR-ESCROW-ALREADY-COMPLETED)

        ;; Require all parties to have signed for cancellation
        (asserts! (and
            (get buyer-signed escrow-data)
            (get seller-signed escrow-data)
            (get agent-signed escrow-data)
        ) ERR-NOT-AUTHORIZED)

        ;; Refund buyer
        (try! (as-contract (stx-transfer?
            (get amount escrow-data)
            tx-sender
            (get buyer escrow-data)
        )))

        ;; Update status to cancelled
        (map-set escrows escrow-id (merge escrow-data { status: "cancelled" }))

        (ok true)
    )
)
