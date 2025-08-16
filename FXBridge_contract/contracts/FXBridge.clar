
;; title: FXBridge
;; version: 1.0.0
;; summary: Synthetic Assets Protocol for Major Currency Pairs
;; description: Create synthetic exposure to traditional forex assets (EUR/USD, GBP/JPY)

;; traits
(define-trait sip-010-trait
  (
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    (get-name () (response (string-ascii 32) uint))
    (get-symbol () (response (string-ascii 32) uint))
    (get-decimals () (response uint uint))
    (get-balance (principal) (response uint uint))
    (get-total-supply () (response uint uint))
    (get-token-uri () (response (optional (string-utf8 256)) uint))
  )
)

;; token definitions
(define-fungible-token syn-eurusd)
(define-fungible-token syn-gbpjpy)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-AUTHORIZED (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u103))
(define-constant ERR-PRICE-TOO-OLD (err u104))
(define-constant ERR-INVALID-PAIR (err u105))
(define-constant ERR-INSUFFICIENT-BALANCE (err u106))

;; Collateral ratio: 150% (150/100)
(define-constant COLLATERAL-RATIO u150)
(define-constant RATIO-PRECISION u100)

;; Price validity period: 1 hour (3600 seconds)
(define-constant PRICE-VALIDITY u3600)

;; Maximum 8 decimal places for precision
(define-constant TOKEN-DECIMALS u8)
(define-constant PRECISION u100000000)

;; data vars
(define-data-var contract-owner principal CONTRACT-OWNER)
(define-data-var oracle-authorized principal CONTRACT-OWNER)

;; data maps
;; Price feeds for currency pairs
(define-map price-feeds
  { pair: (string-ascii 10) }
  { 
    price: uint,
    timestamp: uint,
    updated-by: principal
  }
)

;; User collateral balances (STX collateral)
(define-map user-collateral
  { user: principal }
  { amount: uint }
)

;; User synthetic token positions
(define-map user-positions
  { 
    user: principal,
    pair: (string-ascii 10)
  }
  { 
    synthetic-amount: uint,
    collateral-locked: uint,
    created-at: uint
  }
)

;; Total supply tracking
(define-map total-supplies
  { pair: (string-ascii 10) }
  { supply: uint }
)

;; public functions

;; Administrative functions
(define-public (set-contract-owner (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-OWNER-ONLY)
    (var-set contract-owner new-owner)
    (ok true)
  )
)

(define-public (set-oracle-authorized (new-oracle principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-OWNER-ONLY)
    (var-set oracle-authorized new-oracle)
    (ok true)
  )
)

;; Oracle price update function
(define-public (update-price (pair (string-ascii 10)) (price uint))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-authorized)) ERR-NOT-AUTHORIZED)
    (asserts! (> price u0) ERR-INVALID-AMOUNT)
    (map-set price-feeds
      { pair: pair }
      {
        price: price,
        timestamp: block-height,
        updated-by: tx-sender
      }
    )
    (ok true)
  )
)

;; Deposit STX collateral
(define-public (deposit-collateral (amount uint))
  (let (
    (current-balance (default-to u0 (get amount (map-get? user-collateral { user: tx-sender }))))
  )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set user-collateral
      { user: tx-sender }
      { amount: (+ current-balance amount) }
    )
    (ok amount)
  )
)

;; Withdraw STX collateral
(define-public (withdraw-collateral (amount uint))
  (let (
    (current-balance (default-to u0 (get amount (map-get? user-collateral { user: tx-sender }))))
    (eurusd-position (default-to u0 (get synthetic-amount (map-get? user-positions { user: tx-sender, pair: "EURUSD" }))))
    (gbpjpy-position (default-to u0 (get synthetic-amount (map-get? user-positions { user: tx-sender, pair: "GBPJPY" }))))
  )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= current-balance amount) ERR-INSUFFICIENT-BALANCE)
    ;; Check if withdrawal would leave sufficient collateral for positions
    (asserts! (>= (- current-balance amount) 
                  (+ (get-required-collateral "EURUSD" eurusd-position)
                     (get-required-collateral "GBPJPY" gbpjpy-position))) 
              ERR-INSUFFICIENT-COLLATERAL)
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    (map-set user-collateral
      { user: tx-sender }
      { amount: (- current-balance amount) }
    )
    (ok amount)
  )
)

;; Mint synthetic tokens
(define-public (mint-synthetic (pair (string-ascii 10)) (amount uint))
  (let (
    (price-data (unwrap! (map-get? price-feeds { pair: pair }) ERR-INVALID-PAIR))
    (current-collateral (default-to u0 (get amount (map-get? user-collateral { user: tx-sender }))))
    (current-position (default-to u0 (get synthetic-amount (map-get? user-positions { user: tx-sender, pair: pair }))))
    (required-collateral (get-required-collateral pair (+ current-position amount)))
    (current-supply (default-to u0 (get supply (map-get? total-supplies { pair: pair }))))
  )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (< (- block-height (get timestamp price-data)) PRICE-VALIDITY) ERR-PRICE-TOO-OLD)
    (asserts! (>= current-collateral required-collateral) ERR-INSUFFICIENT-COLLATERAL)
    
    ;; Mint tokens based on pair
    (asserts! (or (is-eq pair "EURUSD") (is-eq pair "GBPJPY")) ERR-INVALID-PAIR)
    (if (is-eq pair "EURUSD")
      (try! (ft-mint? syn-eurusd amount tx-sender))
      (try! (ft-mint? syn-gbpjpy amount tx-sender))
    )
    
    ;; Update user position
    (map-set user-positions
      { user: tx-sender, pair: pair }
      {
        synthetic-amount: (+ current-position amount),
        collateral-locked: required-collateral,
        created-at: block-height
      }
    )
    
    ;; Update total supply
    (map-set total-supplies
      { pair: pair }
      { supply: (+ current-supply amount) }
    )
    
    (ok amount)
  )
)

;; Burn synthetic tokens
(define-public (burn-synthetic (pair (string-ascii 10)) (amount uint))
  (let (
    (current-position (default-to u0 (get synthetic-amount (map-get? user-positions { user: tx-sender, pair: pair }))))
    (current-collateral-locked (default-to u0 (get collateral-locked (map-get? user-positions { user: tx-sender, pair: pair }))))
    (current-supply (default-to u0 (get supply (map-get? total-supplies { pair: pair }))))
    (new-position (- current-position amount))
    (new-collateral-locked (get-required-collateral pair new-position))
  )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= current-position amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Burn tokens based on pair
    (asserts! (or (is-eq pair "EURUSD") (is-eq pair "GBPJPY")) ERR-INVALID-PAIR)
    (if (is-eq pair "EURUSD")
      (try! (ft-burn? syn-eurusd amount tx-sender))
      (try! (ft-burn? syn-gbpjpy amount tx-sender))
    )
    
    ;; Update user position
    (if (is-eq new-position u0)
      (map-delete user-positions { user: tx-sender, pair: pair })
      (map-set user-positions
        { user: tx-sender, pair: pair }
        {
          synthetic-amount: new-position,
          collateral-locked: new-collateral-locked,
          created-at: block-height
        }
      )
    )
    
    ;; Update total supply
    (map-set total-supplies
      { pair: pair }
      { supply: (- current-supply amount) }
    )
    
    (ok amount)
  )
)

;; Transfer synthetic tokens
(define-public (transfer-synthetic (pair (string-ascii 10)) (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (begin
    (asserts! (is-eq tx-sender sender) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq pair "EURUSD") (is-eq pair "GBPJPY")) ERR-INVALID-PAIR)
    (if (is-eq pair "EURUSD")
      (ft-transfer? syn-eurusd amount sender recipient)
      (ft-transfer? syn-gbpjpy amount sender recipient)
    )
  )
)

;; read only functions

;; Get current price for a currency pair
(define-read-only (get-price (pair (string-ascii 10)))
  (map-get? price-feeds { pair: pair })
)

;; Get user collateral balance
(define-read-only (get-user-collateral (user principal))
  (default-to u0 (get amount (map-get? user-collateral { user: user })))
)

;; Get user position for a currency pair
(define-read-only (get-user-position (user principal) (pair (string-ascii 10)))
  (map-get? user-positions { user: user, pair: pair })
)

;; Get total supply for a currency pair
(define-read-only (get-total-supply (pair (string-ascii 10)))
  (default-to u0 (get supply (map-get? total-supplies { pair: pair })))
)

;; Get synthetic token balance for a user
(define-read-only (get-synthetic-balance (user principal) (pair (string-ascii 10)))
  (if (is-eq pair "EURUSD")
    (ft-get-balance syn-eurusd user)
    (if (is-eq pair "GBPJPY")
      (ft-get-balance syn-gbpjpy user)
      u0
    )
  )
)

;; Calculate required collateral for a position
(define-read-only (get-required-collateral (pair (string-ascii 10)) (synthetic-amount uint))
  (let (
    (price-data (map-get? price-feeds { pair: pair }))
  )
    (match price-data
      price-info (/ (* (* synthetic-amount (get price price-info)) COLLATERAL-RATIO) (* RATIO-PRECISION PRECISION))
      u0
    )
  )
)

;; Check if price is valid (not too old)
(define-read-only (is-price-valid (pair (string-ascii 10)))
  (let (
    (price-data (map-get? price-feeds { pair: pair }))
  )
    (match price-data
      price-info (< (- block-height (get timestamp price-info)) PRICE-VALIDITY)
      false
    )
  )
)

;; Get contract information
(define-read-only (get-contract-info)
  {
    owner: (var-get contract-owner),
    oracle: (var-get oracle-authorized),
    collateral-ratio: COLLATERAL-RATIO,
    price-validity: PRICE-VALIDITY,
    decimals: TOKEN-DECIMALS
  }
)

;; SIP-010 compliance for EURUSD
(define-read-only (get-name-eurusd)
  (ok "Synthetic EUR/USD")
)

(define-read-only (get-symbol-eurusd)
  (ok "synEURUSD")
)

(define-read-only (get-decimals-eurusd)
  (ok TOKEN-DECIMALS)
)

(define-read-only (get-balance-eurusd (account principal))
  (ok (ft-get-balance syn-eurusd account))
)

(define-read-only (get-total-supply-eurusd)
  (ok (ft-get-supply syn-eurusd))
)

(define-read-only (get-token-uri-eurusd)
  (ok none)
)

;; SIP-010 compliance for GBPJPY
(define-read-only (get-name-gbpjpy)
  (ok "Synthetic GBP/JPY")
)

(define-read-only (get-symbol-gbpjpy)
  (ok "synGBPJPY")
)

(define-read-only (get-decimals-gbpjpy)
  (ok TOKEN-DECIMALS)
)

(define-read-only (get-balance-gbpjpy (account principal))
  (ok (ft-get-balance syn-gbpjpy account))
)

(define-read-only (get-total-supply-gbpjpy)
  (ok (ft-get-supply syn-gbpjpy))
)

(define-read-only (get-token-uri-gbpjpy)
  (ok none)
)

;; private functions

;; Initialize contract (called once during deployment)
(begin
  (map-set price-feeds 
    { pair: "EURUSD" }
    { price: u110000000, timestamp: block-height, updated-by: CONTRACT-OWNER }
  )
  (map-set price-feeds 
    { pair: "GBPJPY" }
    { price: u18500000000, timestamp: block-height, updated-by: CONTRACT-OWNER }
  )
  (map-set total-supplies { pair: "EURUSD" } { supply: u0 })
  (map-set total-supplies { pair: "GBPJPY" } { supply: u0 })
)
