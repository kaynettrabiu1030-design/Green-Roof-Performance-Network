;; Cooling Credit Marketplace Contract
;; Issue credits for verified urban heat island mitigation and energy savings

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-unauthorized (err u402))
(define-constant err-invalid-input (err u403))
(define-constant err-insufficient-credits (err u404))
(define-constant err-insufficient-funds (err u405))
(define-constant err-listing-inactive (err u406))

;; Credit issuance rate: 1 credit per 100 kWh saved
(define-constant credits-per-kwh u100)

;; Data Variables
(define-data-var credit-id-nonce uint u0)
(define-data-var listing-id-nonce uint u0)
(define-data-var total-credits-issued uint u0)
(define-data-var total-credits-traded uint u0)

;; Data Maps
(define-map credit-balances principal uint)

(define-map credit-issuances
  uint
  {
    roof-id: uint,
    recipient: principal,
    amount: uint,
    energy-saved-kwh: uint,
    verification-date: uint,
    verified-by: principal,
    metadata: (string-ascii 200)
  }
)

(define-map marketplace-listings
  uint
  {
    seller: principal,
    credits-amount: uint,
    price-per-credit: uint,
    total-price: uint,
    active: bool,
    created-at: uint,
    expires-at: uint
  }
)

(define-map trade-history
  uint
  {
    listing-id: uint,
    buyer: principal,
    seller: principal,
    credits-amount: uint,
    total-price: uint,
    timestamp: uint
  }
)

(define-map verified-validators principal bool)

(define-map roof-credit-earnings
  uint
  {
    total-credits: uint,
    total-kwh: uint,
    last-issuance: uint
  }
)

;; Private Functions
(define-private (calculate-credits (energy-saved-kwh uint))
  (/ (* energy-saved-kwh u1000) credits-per-kwh)
)

(define-private (mint-credits (recipient principal) (amount uint))
  (let
    (
      (current-balance (default-to u0 (map-get? credit-balances recipient)))
    )
    (map-set credit-balances recipient (+ current-balance amount))
    (var-set total-credits-issued (+ (var-get total-credits-issued) amount))
  )
)

(define-private (burn-credits (holder principal) (amount uint))
  (let
    (
      (current-balance (default-to u0 (map-get? credit-balances holder)))
    )
    (if (>= current-balance amount)
      (begin
        (map-set credit-balances holder (- current-balance amount))
        (ok true)
      )
      err-insufficient-credits
    )
  )
)

(define-private (transfer-credits (from principal) (to principal) (amount uint))
  (let
    (
      (from-balance (default-to u0 (map-get? credit-balances from)))
      (to-balance (default-to u0 (map-get? credit-balances to)))
    )
    (asserts! (>= from-balance amount) err-insufficient-credits)
    (map-set credit-balances from (- from-balance amount))
    (map-set credit-balances to (+ to-balance amount))
    (ok true)
  )
)

;; Public Functions
(define-public (issue-credits
  (roof-id uint)
  (recipient principal)
  (energy-saved-kwh uint)
  (metadata (string-ascii 200))
)
  (let
    (
      (credit-id (+ (var-get credit-id-nonce) u1))
      (credits-amount (calculate-credits energy-saved-kwh))
      (current-earnings (default-to 
        { total-credits: u0, total-kwh: u0, last-issuance: u0 }
        (map-get? roof-credit-earnings roof-id)))
    )
    (asserts! (default-to false (map-get? verified-validators tx-sender)) err-unauthorized)
    (asserts! (> energy-saved-kwh u0) err-invalid-input)
    
    (map-set credit-issuances credit-id
      {
        roof-id: roof-id,
        recipient: recipient,
        amount: credits-amount,
        energy-saved-kwh: energy-saved-kwh,
        verification-date: stacks-block-height,
        verified-by: tx-sender,
        metadata: metadata
      }
    )
    
    (mint-credits recipient credits-amount)
    
    (map-set roof-credit-earnings roof-id
      {
        total-credits: (+ (get total-credits current-earnings) credits-amount),
        total-kwh: (+ (get total-kwh current-earnings) energy-saved-kwh),
        last-issuance: stacks-block-height
      }
    )
    
    (var-set credit-id-nonce credit-id)
    (ok credit-id)
  )
)

(define-public (create-listing
  (credits-amount uint)
  (price-per-credit uint)
  (duration-blocks uint)
)
  (let
    (
      (listing-id (+ (var-get listing-id-nonce) u1))
      (seller-balance (default-to u0 (map-get? credit-balances tx-sender)))
      (total-price (* credits-amount price-per-credit))
    )
    (asserts! (>= seller-balance credits-amount) err-insufficient-credits)
    (asserts! (> credits-amount u0) err-invalid-input)
    (asserts! (> price-per-credit u0) err-invalid-input)
    
    (try! (burn-credits tx-sender credits-amount))
    
    (map-set marketplace-listings listing-id
      {
        seller: tx-sender,
        credits-amount: credits-amount,
        price-per-credit: price-per-credit,
        total-price: total-price,
        active: true,
        created-at: stacks-block-height,
        expires-at: (+ stacks-block-height duration-blocks)
      }
    )
    
    (var-set listing-id-nonce listing-id)
    (ok listing-id)
  )
)

(define-public (purchase-credits (listing-id uint))
  (let
    (
      (listing (unwrap! (map-get? marketplace-listings listing-id) err-not-found))
      (trade-id (+ (var-get listing-id-nonce) u1))
    )
    (asserts! (get active listing) err-listing-inactive)
    (asserts! (< stacks-block-height (get expires-at listing)) err-listing-inactive)
    
    ;; In a real implementation, this would handle STX transfer
    ;; For now, we just transfer the credits
    (mint-credits tx-sender (get credits-amount listing))
    
    (map-set marketplace-listings listing-id
      (merge listing { active: false })
    )
    
    (map-set trade-history trade-id
      {
        listing-id: listing-id,
        buyer: tx-sender,
        seller: (get seller listing),
        credits-amount: (get credits-amount listing),
        total-price: (get total-price listing),
        timestamp: stacks-block-height
      }
    )
    
    (var-set total-credits-traded 
      (+ (var-get total-credits-traded) (get credits-amount listing)))
    
    (ok trade-id)
  )
)

(define-public (cancel-listing (listing-id uint))
  (let
    (
      (listing (unwrap! (map-get? marketplace-listings listing-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get seller listing)) err-unauthorized)
    (asserts! (get active listing) err-listing-inactive)
    
    ;; Return credits to seller
    (mint-credits tx-sender (get credits-amount listing))
    
    (map-set marketplace-listings listing-id
      (merge listing { active: false })
    )
    (ok true)
  )
)

(define-public (transfer-credits-direct (to principal) (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-input)
    (try! (transfer-credits tx-sender to amount))
    (ok true)
  )
)

(define-public (add-validator (validator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set verified-validators validator true)
    (ok true)
  )
)

(define-public (remove-validator (validator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete verified-validators validator)
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-credit-balance (holder principal))
  (ok (default-to u0 (map-get? credit-balances holder)))
)

(define-read-only (get-credit-issuance (credit-id uint))
  (map-get? credit-issuances credit-id)
)

(define-read-only (get-listing (listing-id uint))
  (map-get? marketplace-listings listing-id)
)

(define-read-only (get-trade (trade-id uint))
  (map-get? trade-history trade-id)
)

(define-read-only (get-roof-earnings (roof-id uint))
  (map-get? roof-credit-earnings roof-id)
)

(define-read-only (get-total-credits-issued)
  (ok (var-get total-credits-issued))
)

(define-read-only (get-total-credits-traded)
  (ok (var-get total-credits-traded))
)

(define-read-only (is-validator (validator principal))
  (ok (default-to false (map-get? verified-validators validator)))
)

(define-read-only (calculate-credit-value (energy-saved-kwh uint))
  (ok (calculate-credits energy-saved-kwh))
)

;; title: cooling-credit-marketplace
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

