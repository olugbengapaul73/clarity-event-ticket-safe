;; title: ticket-core
;; version: 1.0.0
;; summary: Fraud-proof event ticketing system with anti-scalping and venue verification
;; description: Comprehensive ticketing contract with seat assignments, transfer controls,
;;              resale limits, dynamic QR generation, and venue validation capabilities

;; ========================================
;; Constants
;; ========================================

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-ticket-not-found (err u102))
(define-constant err-already-scanned (err u103))
(define-constant err-transfer-limit-reached (err u104))
(define-constant err-price-exceeds-limit (err u105))
(define-constant err-seat-already-taken (err u106))
(define-constant err-invalid-ticket (err u107))
(define-constant err-ticket-locked (err u108))
(define-constant err-venue-only (err u109))
(define-constant err-invalid-qr-token (err u110))

;; Maximum number of transfers allowed per ticket (anti-scalping)
(define-constant max-transfers u3)

;; ========================================
;; Data Variables
;; ========================================

(define-data-var ticket-id-nonce uint u0)
(define-data-var venue-operator principal contract-owner)
(define-data-var base-ticket-price uint u1000000) ;; 1 STX in micro-STX

;; ========================================
;; Data Maps
;; ========================================

;; Core ticket data structure
(define-map tickets
  { ticket-id: uint }
  {
    owner: principal,
    event-name: (string-ascii 100),
    seat-number: (string-ascii 20),
    original-price: uint,
    max-resale-price: uint,
    transfer-count: uint,
    is-scanned: bool,
    is-locked: bool,
    qr-token-hash: (buff 32),
    event-date: uint
  }
)

;; Track seat assignments to prevent double-booking
(define-map seat-assignments
  { event-name: (string-ascii 100), seat-number: (string-ascii 20) }
  { ticket-id: uint, is-occupied: bool }
)

;; QR token validation data
(define-map qr-tokens
  { qr-token-hash: (buff 32) }
  { ticket-id: uint, generated-at: uint, is-valid: bool }
)

;; Transfer history tracking
(define-map transfer-history
  { ticket-id: uint, transfer-index: uint }
  { from: principal, to: principal, price: uint, timestamp: uint }
)

;; Event metadata
(define-map events
  { event-name: (string-ascii 100) }
  { total-seats: uint, tickets-sold: uint, event-date: uint }
)

;; ========================================
;; Private Functions
;; ========================================

(define-private (generate-qr-hash (ticket-id uint) (timestamp uint))
  (sha256 (concat
    (unwrap-panic (to-consensus-buff? ticket-id))
    (unwrap-panic (to-consensus-buff? timestamp))
  ))
)

(define-private (is-valid-price (ticket-id uint) (offered-price uint))
  (match (map-get? tickets { ticket-id: ticket-id })
    ticket-data
      (if (<= offered-price (get max-resale-price ticket-data))
        true
        false
      )
    false
  )
)

(define-private (increment-transfer-count (ticket-id uint))
  (match (map-get? tickets { ticket-id: ticket-id })
    ticket-data
      (let ((new-count (+ (get transfer-count ticket-data) u1)))
        (map-set tickets
          { ticket-id: ticket-id }
          (merge ticket-data { transfer-count: new-count })
        )
        (ok new-count)
      )
    (err err-ticket-not-found)
  )
)

(define-private (record-transfer (ticket-id uint) (from principal) (to principal) (price uint))
  (let
    (
      (ticket-data (unwrap! (map-get? tickets { ticket-id: ticket-id }) err-ticket-not-found))
      (transfer-index (get transfer-count ticket-data))
      (current-height stacks-block-height)
    )
    (map-set transfer-history
      { ticket-id: ticket-id, transfer-index: transfer-index }
      { from: from, to: to, price: price, timestamp: current-height }
    )
    (ok true)
  )
)

;; ========================================
;; Read-Only Functions
;; ========================================

(define-read-only (get-ticket-info (ticket-id uint))
  (map-get? tickets { ticket-id: ticket-id })
)

(define-read-only (get-ticket-owner (ticket-id uint))
  (match (map-get? tickets { ticket-id: ticket-id })
    ticket-data (ok (get owner ticket-data))
    err-ticket-not-found
  )
)

(define-read-only (get-transfer-count (ticket-id uint))
  (match (map-get? tickets { ticket-id: ticket-id })
    ticket-data (ok (get transfer-count ticket-data))
    err-ticket-not-found
  )
)

(define-read-only (is-seat-available (event-name (string-ascii 100)) (seat-number (string-ascii 20)))
  (match (map-get? seat-assignments { event-name: event-name, seat-number: seat-number })
    seat-data (ok (not (get is-occupied seat-data)))
    (ok true) ;; If not in map, it's available
  )
)

(define-read-only (get-event-info (event-name (string-ascii 100)))
  (map-get? events { event-name: event-name })
)

(define-read-only (verify-qr-token (qr-token-hash (buff 32)))
  (match (map-get? qr-tokens { qr-token-hash: qr-token-hash })
    qr-data (ok (get is-valid qr-data))
    (ok false)
  )
)

(define-read-only (get-transfer-history (ticket-id uint) (transfer-index uint))
  (map-get? transfer-history { ticket-id: ticket-id, transfer-index: transfer-index })
)

(define-read-only (can-transfer (ticket-id uint))
  (match (map-get? tickets { ticket-id: ticket-id })
    ticket-data
      (ok (and
        (< (get transfer-count ticket-data) max-transfers)
        (not (get is-locked ticket-data))
        (not (get is-scanned ticket-data))
      ))
    err-ticket-not-found
  )
)

;; ========================================
;; Public Functions - Administration
;; ========================================

(define-public (set-venue-operator (new-operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set venue-operator new-operator)
    (ok true)
  )
)

(define-public (set-base-price (new-price uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set base-ticket-price new-price)
    (ok true)
  )
)

(define-public (create-event (event-name (string-ascii 100)) (total-seats uint) (event-date uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set events
      { event-name: event-name }
      { total-seats: total-seats, tickets-sold: u0, event-date: event-date }
    )
    (ok true)
  )
)

;; ========================================
;; Public Functions - Ticket Operations
;; ========================================

(define-public (mint-ticket
  (event-name (string-ascii 100))
  (seat-number (string-ascii 20))
  (max-resale-multiplier uint)
  (event-date uint)
)
  (let
    (
      (ticket-id (var-get ticket-id-nonce))
      (original-price (var-get base-ticket-price))
      (max-resale-price (* original-price max-resale-multiplier))
      (qr-hash (generate-qr-hash ticket-id stacks-block-height))
    )
    ;; Check if seat is available
    (asserts! (unwrap! (is-seat-available event-name seat-number) err-seat-already-taken)
              err-seat-already-taken)
    
    ;; Create ticket
    (map-set tickets
      { ticket-id: ticket-id }
      {
        owner: tx-sender,
        event-name: event-name,
        seat-number: seat-number,
        original-price: original-price,
        max-resale-price: max-resale-price,
        transfer-count: u0,
        is-scanned: false,
        is-locked: false,
        qr-token-hash: qr-hash,
        event-date: event-date
      }
    )
    
    ;; Mark seat as occupied
    (map-set seat-assignments
      { event-name: event-name, seat-number: seat-number }
      { ticket-id: ticket-id, is-occupied: true }
    )
    
    ;; Create QR token
    (map-set qr-tokens
      { qr-token-hash: qr-hash }
      { ticket-id: ticket-id, generated-at: stacks-block-height, is-valid: true }
    )
    
    ;; Increment nonce
    (var-set ticket-id-nonce (+ ticket-id u1))
    
    (ok ticket-id)
  )
)

(define-public (transfer-ticket (ticket-id uint) (recipient principal) (price uint))
  (let
    (
      (ticket-data (unwrap! (map-get? tickets { ticket-id: ticket-id }) err-ticket-not-found))
    )
    ;; Verify ownership
    (asserts! (is-eq tx-sender (get owner ticket-data)) err-not-token-owner)
    
    ;; Check transfer limit
    (asserts! (< (get transfer-count ticket-data) max-transfers) err-transfer-limit-reached)
    
    ;; Check if ticket is locked or scanned
    (asserts! (not (get is-locked ticket-data)) err-ticket-locked)
    (asserts! (not (get is-scanned ticket-data)) err-already-scanned)
    
    ;; Verify price doesn't exceed limit
    (asserts! (is-valid-price ticket-id price) err-price-exceeds-limit)
    
    ;; Record transfer
    (unwrap! (record-transfer ticket-id tx-sender recipient price) err-ticket-not-found)
    
    ;; Update owner and increment transfer count
    (map-set tickets
      { ticket-id: ticket-id }
      (merge ticket-data { owner: recipient })
    )
    
    (unwrap! (increment-transfer-count ticket-id) err-ticket-not-found)
    
    (ok true)
  )
)

(define-public (regenerate-qr-token (ticket-id uint))
  (let
    (
      (ticket-data (unwrap! (map-get? tickets { ticket-id: ticket-id }) err-ticket-not-found))
      (new-qr-hash (generate-qr-hash ticket-id stacks-block-height))
      (old-qr-hash (get qr-token-hash ticket-data))
    )
    ;; Verify ownership
    (asserts! (is-eq tx-sender (get owner ticket-data)) err-not-token-owner)
    
    ;; Invalidate old QR token
    (map-set qr-tokens
      { qr-token-hash: old-qr-hash }
      (merge (unwrap-panic (map-get? qr-tokens { qr-token-hash: old-qr-hash }))
             { is-valid: false })
    )
    
    ;; Create new QR token
    (map-set qr-tokens
      { qr-token-hash: new-qr-hash }
      { ticket-id: ticket-id, generated-at: stacks-block-height, is-valid: true }
    )
    
    ;; Update ticket with new QR hash
    (map-set tickets
      { ticket-id: ticket-id }
      (merge ticket-data { qr-token-hash: new-qr-hash })
    )
    
    (ok new-qr-hash)
  )
)

;; ========================================
;; Public Functions - Venue Operations
;; ========================================

(define-public (validate-and-scan (qr-token-hash (buff 32)))
  (let
    (
      (qr-data (unwrap! (map-get? qr-tokens { qr-token-hash: qr-token-hash }) err-invalid-qr-token))
      (ticket-id (get ticket-id qr-data))
      (ticket-data (unwrap! (map-get? tickets { ticket-id: ticket-id }) err-ticket-not-found))
    )
    ;; Verify caller is venue operator
    (asserts! (is-eq tx-sender (var-get venue-operator)) err-venue-only)
    
    ;; Check QR token is valid
    (asserts! (get is-valid qr-data) err-invalid-qr-token)
    
    ;; Check ticket hasn't been scanned
    (asserts! (not (get is-scanned ticket-data)) err-already-scanned)
    
    ;; Mark ticket as scanned
    (map-set tickets
      { ticket-id: ticket-id }
      (merge ticket-data { is-scanned: true, is-locked: true })
    )
    
    ;; Invalidate QR token after use
    (map-set qr-tokens
      { qr-token-hash: qr-token-hash }
      (merge qr-data { is-valid: false })
    )
    
    (ok ticket-id)
  )
)

(define-public (lock-ticket (ticket-id uint))
  (let
    (
      (ticket-data (unwrap! (map-get? tickets { ticket-id: ticket-id }) err-ticket-not-found))
    )
    (asserts! (is-eq tx-sender (get owner ticket-data)) err-not-token-owner)
    
    (map-set tickets
      { ticket-id: ticket-id }
      (merge ticket-data { is-locked: true })
    )
    
    (ok true)
  )
)

