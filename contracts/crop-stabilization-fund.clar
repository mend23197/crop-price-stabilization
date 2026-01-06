;; Crop Price Stabilization Fund Contract
;; Automatically releases funds to farmers when commodity prices drop below thresholds

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-already-registered (err u102))
(define-constant err-not-registered (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-invalid-price (err u106))
(define-constant err-no-threshold-set (err u107))
(define-constant err-already-claimed (err u108))
(define-constant err-contract-inactive (err u109))
(define-constant err-invalid-crop (err u110))
(define-constant err-price-above-threshold (err u111))
(define-constant err-transfer-failed (err u112))
(define-constant err-farmer-inactive (err u113))

;; Price precision multiplier (2 decimal places)
(define-constant price-precision u100)

;; Minimum compensation percentage (10% of price drop)
(define-constant min-compensation-rate u10)

;; Maximum compensation per claim (in microSTX)
(define-constant max-claim-amount u100000000)

;; Data Variables
(define-data-var pool-balance uint u0)
(define-data-var oracle-address principal tx-sender)
(define-data-var contract-active bool true)
(define-data-var total-disbursed uint u0)
(define-data-var total-farmers uint u0)
(define-data-var claim-counter uint u0)

;; Data Maps

;; Farmer registration data
(define-map farmers
  principal
  {
    registered-at: uint,
    active: bool,
    total-claims: uint,
    total-received: uint,
    last-claim-block: uint
  }
)

;; Farmer crop registrations
(define-map farmer-crops
  { farmer: principal, crop-id: (string-ascii 32) }
  {
    registered: bool,
    registered-at: uint
  }
)

;; Price thresholds for each crop
(define-map price-thresholds
  (string-ascii 32)
  {
    threshold-price: uint,
    set-at: uint,
    set-by: principal
  }
)

;; Current market prices
(define-map current-prices
  (string-ascii 32)
  {
    price: uint,
    updated-at: uint,
    updated-by: principal
  }
)

;; Claim records
(define-map claims
  uint
  {
    farmer: principal,
    crop-id: (string-ascii 32),
    claim-block: uint,
    price-at-claim: uint,
    threshold-price: uint,
    compensation-amount: uint,
    disbursed: bool
  }
)

;; Farmer claim tracking to prevent duplicate claims in same period
(define-map recent-claims
  { farmer: principal, crop-id: (string-ascii 32), block-height: uint }
  bool
)

;; Read-only functions

(define-read-only (get-pool-balance)
  (var-get pool-balance)
)

(define-read-only (get-oracle-address)
  (var-get oracle-address)
)

(define-read-only (is-contract-active)
  (var-get contract-active)
)

(define-read-only (get-total-disbursed)
  (var-get total-disbursed)
)

(define-read-only (get-total-farmers)
  (var-get total-farmers)
)

(define-read-only (get-farmer-info (farmer principal))
  (map-get? farmers farmer)
)

(define-read-only (is-farmer-registered (farmer principal))
  (match (map-get? farmers farmer)
    farmer-data (get active farmer-data)
    false
  )
)

(define-read-only (is-crop-registered (farmer principal) (crop-id (string-ascii 32)))
  (default-to false
    (get registered (map-get? farmer-crops { farmer: farmer, crop-id: crop-id }))
  )
)

(define-read-only (get-price-threshold (crop-id (string-ascii 32)))
  (map-get? price-thresholds crop-id)
)

(define-read-only (get-current-price (crop-id (string-ascii 32)))
  (map-get? current-prices crop-id)
)

(define-read-only (get-claim-info (claim-id uint))
  (map-get? claims claim-id)
)

(define-read-only (check-price-below-threshold (crop-id (string-ascii 32)))
  (let
    (
      (threshold-data (unwrap! (map-get? price-thresholds crop-id) (err err-no-threshold-set)))
      (price-data (unwrap! (map-get? current-prices crop-id) (err err-invalid-price)))
      (threshold (get threshold-price threshold-data))
      (current (get price price-data))
    )
    (ok (< current threshold))
  )
)

(define-read-only (calculate-compensation-amount (crop-id (string-ascii 32)) (base-amount uint))
  (let
    (
      (threshold-data (unwrap! (map-get? price-thresholds crop-id) (err err-no-threshold-set)))
      (price-data (unwrap! (map-get? current-prices crop-id) (err err-invalid-price)))
      (threshold (get threshold-price threshold-data))
      (current (get price price-data))
    )
    (if (>= current threshold)
      (ok u0)
      (let
        (
          (price-drop (- threshold current))
          (drop-percentage (/ (* price-drop u100) threshold))
          (compensation (/ (* base-amount drop-percentage) u100))
          (final-amount (if (> compensation max-claim-amount) max-claim-amount compensation))
        )
        (ok final-amount)
      )
    )
  )
)

(define-read-only (has-claimed-recently (farmer principal) (crop-id (string-ascii 32)) (blocks-ago uint))
  (default-to false
    (map-get? recent-claims { farmer: farmer, crop-id: crop-id, block-height: blocks-ago })
  )
)

;; Public functions

;; Administrative functions

(define-public (initialize-pool (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> amount u0) err-invalid-amount)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set pool-balance (+ (var-get pool-balance) amount))
    (ok true)
  )
)

(define-public (set-price-threshold (crop-id (string-ascii 32)) (threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> threshold u0) err-invalid-price)
    (map-set price-thresholds
      crop-id
      {
        threshold-price: threshold,
        set-at: stacks-block-height,
        set-by: tx-sender
      }
    )
    (ok true)
  )
)

(define-public (update-oracle (new-oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set oracle-address new-oracle)
    (ok true)
  )
)

(define-public (toggle-contract-status)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-active (not (var-get contract-active)))
    (ok (var-get contract-active))
  )
)

(define-public (withdraw-funds (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get pool-balance)) err-insufficient-funds)
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    (var-set pool-balance (- (var-get pool-balance) amount))
    (ok true)
  )
)

;; Farmer functions

(define-public (register-farmer)
  (let
    ((existing-farmer (map-get? farmers tx-sender)))
    (asserts! (is-none existing-farmer) err-already-registered)
    (map-set farmers
      tx-sender
      {
        registered-at: stacks-block-height,
        active: true,
        total-claims: u0,
        total-received: u0,
        last-claim-block: u0
      }
    )
    (var-set total-farmers (+ (var-get total-farmers) u1))
    (ok true)
  )
)

(define-public (register-crop (crop-id (string-ascii 32)))
  (begin
    (asserts! (is-farmer-registered tx-sender) err-not-registered)
    (asserts! (not (is-crop-registered tx-sender crop-id)) err-already-registered)
    (map-set farmer-crops
      { farmer: tx-sender, crop-id: crop-id }
      {
        registered: true,
        registered-at: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (deactivate-farmer-account)
  (let
    ((farmer-data (unwrap! (map-get? farmers tx-sender) err-not-registered)))
    (map-set farmers
      tx-sender
      (merge farmer-data { active: false })
    )
    (ok true)
  )
)

;; Price oracle functions

(define-public (update-current-price (crop-id (string-ascii 32)) (new-price uint))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-address)) err-not-authorized)
    (asserts! (> new-price u0) err-invalid-price)
    (map-set current-prices
      crop-id
      {
        price: new-price,
        updated-at: stacks-block-height,
        updated-by: tx-sender
      }
    )
    (ok true)
  )
)

(define-public (batch-update-prices (crop-id-1 (string-ascii 32)) (price-1 uint)
                                    (crop-id-2 (string-ascii 32)) (price-2 uint))
  (begin
    (try! (update-current-price crop-id-1 price-1))
    (try! (update-current-price crop-id-2 price-2))
    (ok true)
  )
)

;; Claim functions

(define-public (submit-claim (crop-id (string-ascii 32)) (requested-amount uint))
  (let
    (
      (farmer-data (unwrap! (map-get? farmers tx-sender) err-not-registered))
      (threshold-data (unwrap! (map-get? price-thresholds crop-id) err-no-threshold-set))
      (price-data (unwrap! (map-get? current-prices crop-id) err-invalid-price))
      (threshold (get threshold-price threshold-data))
      (current-price (get price price-data))
      (claim-id (var-get claim-counter))
    )
    (asserts! (var-get contract-active) err-contract-inactive)
    (asserts! (get active farmer-data) err-farmer-inactive)
    (asserts! (is-crop-registered tx-sender crop-id) err-invalid-crop)
    (asserts! (< current-price threshold) err-price-above-threshold)
    (asserts! (not (has-claimed-recently tx-sender crop-id u10)) err-already-claimed)
    (asserts! (> requested-amount u0) err-invalid-amount)
    
    (let
      (
        (compensation (unwrap! (calculate-compensation-amount crop-id requested-amount) err-invalid-amount))
      )
      (asserts! (<= compensation (var-get pool-balance)) err-insufficient-funds)
      
      (map-set claims
        claim-id
        {
          farmer: tx-sender,
          crop-id: crop-id,
          claim-block: stacks-block-height,
          price-at-claim: current-price,
          threshold-price: threshold,
          compensation-amount: compensation,
          disbursed: true
        }
      )
      
      (map-set recent-claims
        { farmer: tx-sender, crop-id: crop-id, block-height: stacks-block-height }
        true
      )
      
      (try! (as-contract (stx-transfer? compensation tx-sender (get farmer (unwrap! (map-get? claims claim-id) err-transfer-failed)))))
      
      (map-set farmers
        tx-sender
        (merge farmer-data
          {
            total-claims: (+ (get total-claims farmer-data) u1),
            total-received: (+ (get total-received farmer-data) compensation),
            last-claim-block: stacks-block-height
          }
        )
      )
      
      (var-set pool-balance (- (var-get pool-balance) compensation))
      (var-set total-disbursed (+ (var-get total-disbursed) compensation))
      (var-set claim-counter (+ claim-id u1))
      
      (ok claim-id)
    )
  )
)

;; Emergency claim processing by owner
(define-public (process-emergency-claim (farmer principal) (crop-id (string-ascii 32)) (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-farmer-registered farmer) err-not-registered)
    (asserts! (<= amount (var-get pool-balance)) err-insufficient-funds)
    
    (let
      (
        (farmer-data (unwrap! (map-get? farmers farmer) err-not-registered))
        (claim-id (var-get claim-counter))
      )
      (map-set claims
        claim-id
        {
          farmer: farmer,
          crop-id: crop-id,
          claim-block: stacks-block-height,
          price-at-claim: u0,
          threshold-price: u0,
          compensation-amount: amount,
          disbursed: true
        }
      )
      
      (try! (as-contract (stx-transfer? amount tx-sender farmer)))
      
      (map-set farmers
        farmer
        (merge farmer-data
          {
            total-claims: (+ (get total-claims farmer-data) u1),
            total-received: (+ (get total-received farmer-data) amount),
            last-claim-block: stacks-block-height
          }
        )
      )
      
      (var-set pool-balance (- (var-get pool-balance) amount))
      (var-set total-disbursed (+ (var-get total-disbursed) amount))
      (var-set claim-counter (+ claim-id u1))
      
      (ok claim-id)
    )
  )
)

