;; title: credit-market
;; version: 1.0.0
;; summary: Thermal comfort credit market with issuance and trading
;; description: Issue/burn comfort credits; enforce non-degradation clauses

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-unauthorized (err u301))
(define-constant err-insufficient-balance (err u302))
(define-constant err-invalid-amount (err u303))
(define-constant err-self-transfer (err u304))
(define-constant err-below-threshold (err u305))
(define-constant err-participant-not-found (err u306))
(define-constant err-already-burned (err u307))
(define-constant err-transfer-failed (err u308))

;; Credit issuance parameters
(define-constant min-compliance-score u7000)  ;; 70.00 minimum score
(define-constant credits-per-hour u100)  ;; 1.00 credit per hour of compliance
(define-constant max-credits-per-issuance u10000)  ;; 100.00 credits maximum
(define-constant degradation-penalty-threshold u8000)  ;; 80.00 score threshold
(define-constant degradation-lookback-period u2592000)  ;; 30 days in seconds

;; Data Variables
(define-data-var total-credits-issued uint u0)
(define-data-var total-credits-burned uint u0)
(define-data-var issuance-counter uint u0)
(define-data-var transfer-counter uint u0)

;; Data Maps
(define-map credit-balances
  { participant: principal }
  { balance: uint }
)

(define-map credit-issuances
  { issuance-id: uint }
  {
    participant: principal,
    amount: uint,
    compliance-score: uint,
    compliance-hours: uint,
    sensor-id: uint,
    timestamp: uint,
    block-height: uint
  }
)

(define-map credit-burns
  { issuance-id: uint }
  {
    participant: principal,
    amount: uint,
    burned-at: uint,
    burned-by: principal
  }
)

(define-map credit-transfers
  { transfer-id: uint }
  {
    from: principal,
    to: principal,
    amount: uint,
    timestamp: uint
  }
)

(define-map participant-stats
  { participant: principal }
  {
    total-issued: uint,
    total-burned: uint,
    total-sent: uint,
    total-received: uint,
    last-issuance-id: uint
  }
)

(define-map authorized-issuers
  { issuer: principal }
  { authorized: bool }
)

;; Authorization Functions
(define-public (add-issuer (issuer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-issuers { issuer: issuer } { authorized: true }))
  )
)

(define-public (remove-issuer (issuer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-issuers { issuer: issuer } { authorized: false }))
  )
)

;; Helper Functions
(define-private (get-balance-or-default (participant principal))
  (default-to u0 (get balance (map-get? credit-balances { participant: participant })))
)

(define-private (calculate-credit-amount (compliance-score uint) (compliance-hours uint))
  (let
    (
      (base-credits (* compliance-hours credits-per-hour))
      (score-multiplier (if (>= compliance-score degradation-penalty-threshold)
        u100
        (/ (* compliance-score u100) degradation-penalty-threshold)
      ))
      (adjusted-credits (/ (* base-credits score-multiplier) u100))
    )
    (if (> adjusted-credits max-credits-per-issuance)
      max-credits-per-issuance
      adjusted-credits
    )
  )
)

;; Credit Issuance
(define-public (issue-credits
  (participant principal)
  (compliance-score uint)
  (compliance-hours uint)
  (sensor-id uint))
  (let
    (
      (credit-amount (calculate-credit-amount compliance-score compliance-hours))
      (current-balance (get-balance-or-default participant))
      (new-issuance-id (+ (var-get issuance-counter) u1))
      (current-time stacks-block-height)
      (stats (default-to
        { total-issued: u0, total-burned: u0, total-sent: u0, total-received: u0, last-issuance-id: u0 }
        (map-get? participant-stats { participant: participant })
      ))
    )
    ;; Validate authorization
    (asserts! (or
      (is-eq tx-sender contract-owner)
      (default-to false (get authorized (map-get? authorized-issuers { issuer: tx-sender })))
    ) err-unauthorized)
    
    ;; Validate compliance score
    (asserts! (>= compliance-score min-compliance-score) err-below-threshold)
    
    ;; Validate amounts
    (asserts! (> compliance-hours u0) err-invalid-amount)
    (asserts! (> credit-amount u0) err-invalid-amount)
    
    ;; Record issuance
    (map-set credit-issuances
      { issuance-id: new-issuance-id }
      {
        participant: participant,
        amount: credit-amount,
        compliance-score: compliance-score,
        compliance-hours: compliance-hours,
        sensor-id: sensor-id,
        timestamp: current-time,
        block-height: stacks-block-height
      }
    )
    
    ;; Update balance
    (map-set credit-balances
      { participant: participant }
      { balance: (+ current-balance credit-amount) }
    )
    
    ;; Update participant stats
    (map-set participant-stats
      { participant: participant }
      (merge stats {
        total-issued: (+ (get total-issued stats) credit-amount),
        last-issuance-id: new-issuance-id
      })
    )
    
    ;; Update global counters
    (var-set total-credits-issued (+ (var-get total-credits-issued) credit-amount))
    (var-set issuance-counter new-issuance-id)
    
    (ok { issuance-id: new-issuance-id, credits-issued: credit-amount })
  )
)

;; Credit Transfer
(define-public (transfer-credits (amount uint) (recipient principal))
  (let
    (
      (sender-balance (get-balance-or-default tx-sender))
      (recipient-balance (get-balance-or-default recipient))
      (new-transfer-id (+ (var-get transfer-counter) u1))
      (current-time stacks-block-height)
      (sender-stats (default-to
        { total-issued: u0, total-burned: u0, total-sent: u0, total-received: u0, last-issuance-id: u0 }
        (map-get? participant-stats { participant: tx-sender })
      ))
      (recipient-stats (default-to
        { total-issued: u0, total-burned: u0, total-sent: u0, total-received: u0, last-issuance-id: u0 }
        (map-get? participant-stats { participant: recipient })
      ))
    )
    ;; Validations
    (asserts! (not (is-eq tx-sender recipient)) err-self-transfer)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= sender-balance amount) err-insufficient-balance)
    
    ;; Update balances
    (map-set credit-balances
      { participant: tx-sender }
      { balance: (- sender-balance amount) }
    )
    (map-set credit-balances
      { participant: recipient }
      { balance: (+ recipient-balance amount) }
    )
    
    ;; Record transfer
    (map-set credit-transfers
      { transfer-id: new-transfer-id }
      {
        from: tx-sender,
        to: recipient,
        amount: amount,
        timestamp: current-time
      }
    )
    
    ;; Update stats
    (map-set participant-stats
      { participant: tx-sender }
      (merge sender-stats { total-sent: (+ (get total-sent sender-stats) amount) })
    )
    (map-set participant-stats
      { participant: recipient }
      (merge recipient-stats { total-received: (+ (get total-received recipient-stats) amount) })
    )
    
    (var-set transfer-counter new-transfer-id)
    (ok new-transfer-id)
  )
)

;; Credit Burn
(define-public (burn-credits (amount uint))
  (let
    (
      (current-balance (get-balance-or-default tx-sender))
      (new-issuance-id (+ (var-get issuance-counter) u1))
      (current-time stacks-block-height)
      (stats (default-to
        { total-issued: u0, total-burned: u0, total-sent: u0, total-received: u0, last-issuance-id: u0 }
        (map-get? participant-stats { participant: tx-sender })
      ))
    )
    ;; Validations
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= current-balance amount) err-insufficient-balance)
    
    ;; Update balance
    (map-set credit-balances
      { participant: tx-sender }
      { balance: (- current-balance amount) }
    )
    
    ;; Record burn
    (map-set credit-burns
      { issuance-id: new-issuance-id }
      {
        participant: tx-sender,
        amount: amount,
        burned-at: current-time,
        burned-by: tx-sender
      }
    )
    
    ;; Update stats
    (map-set participant-stats
      { participant: tx-sender }
      (merge stats { total-burned: (+ (get total-burned stats) amount) })
    )
    
    ;; Update global counter
    (var-set total-credits-burned (+ (var-get total-credits-burned) amount))
    
    (ok amount)
  )
)

;; Read-Only Functions
(define-read-only (get-balance (participant principal))
  (ok (get-balance-or-default participant))
)

(define-read-only (get-issuance (issuance-id uint))
  (ok (map-get? credit-issuances { issuance-id: issuance-id }))
)

(define-read-only (get-burn-record (issuance-id uint))
  (ok (map-get? credit-burns { issuance-id: issuance-id }))
)

(define-read-only (get-transfer (transfer-id uint))
  (ok (map-get? credit-transfers { transfer-id: transfer-id }))
)

(define-read-only (get-participant-stats (participant principal))
  (ok (map-get? participant-stats { participant: participant }))
)

(define-read-only (get-total-supply)
  (ok (- (var-get total-credits-issued) (var-get total-credits-burned)))
)

(define-read-only (get-total-issued)
  (ok (var-get total-credits-issued))
)

(define-read-only (get-total-burned)
  (ok (var-get total-credits-burned))
)

(define-read-only (get-issuance-count)
  (ok (var-get issuance-counter))
)

(define-read-only (get-transfer-count)
  (ok (var-get transfer-counter))
)

(define-read-only (is-issuer (issuer principal))
  (ok (default-to false (get authorized (map-get? authorized-issuers { issuer: issuer }))))
)

