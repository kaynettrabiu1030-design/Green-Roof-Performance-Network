;; Biodiversity Survey Bounties Contract
;; Rewards for documenting pollinator visits and species diversity

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u500))
(define-constant err-not-found (err u501))
(define-constant err-unauthorized (err u502))
(define-constant err-invalid-input (err u503))
(define-constant err-insufficient-funds (err u504))
(define-constant err-already-claimed (err u505))
(define-constant err-bounty-expired (err u506))

;; Reward amounts (in micro-STX)
(define-constant base-survey-reward u1000000) ;; 1 STX
(define-constant pollinator-sighting-reward u500000) ;; 0.5 STX
(define-constant species-documentation-reward u2000000) ;; 2 STX

;; Data Variables
(define-data-var survey-id-nonce uint u0)
(define-data-var bounty-id-nonce uint u0)
(define-data-var total-rewards-distributed uint u0)

;; Data Maps
(define-map biodiversity-surveys
  uint
  {
    roof-id: uint,
    surveyor: principal,
    survey-date: uint,
    species-count: uint,
    pollinator-count: uint,
    species-list: (string-ascii 500),
    photo-evidence: (string-ascii 200),
    verified: bool,
    reward-claimed: bool
  }
)

(define-map species-records
  { roof-id: uint, species-name: (string-ascii 100) }
  {
    first-documented-by: principal,
    first-documented-at: uint,
    observation-count: uint,
    last-observed: uint
  }
)

(define-map pollinator-visits
  uint
  {
    roof-id: uint,
    observer: principal,
    pollinator-type: (string-ascii 50),
    visit-count: uint,
    observation-date: uint,
    time-of-day: uint,
    weather-conditions: (string-ascii 100)
  }
)

(define-map bounty-programs
  uint
  {
    title: (string-ascii 100),
    description: (string-ascii 300),
    reward-amount: uint,
    target-species: (string-ascii 200),
    active: bool,
    created-by: principal,
    created-at: uint,
    expires-at: uint,
    claimed: bool
  }
)

(define-map roof-biodiversity-scores
  uint
  {
    total-species: uint,
    total-pollinators: uint,
    diversity-index: uint,
    last-survey: uint,
    survey-count: uint
  }
)

(define-map surveyor-stats
  principal
  {
    total-surveys: uint,
    species-discovered: uint,
    total-rewards: uint,
    reputation-score: uint
  }
)

(define-map authorized-verifiers principal bool)

;; Private Functions
(define-private (calculate-diversity-index (species-count uint) (pollinator-count uint))
  (+ (* species-count u10) (* pollinator-count u5))
)

(define-private (calculate-survey-reward (species-count uint) (pollinator-count uint) (is-new-species bool))
  (let
    (
      (base-amount base-survey-reward)
      (species-bonus (* species-count u100000))
      (pollinator-bonus (* pollinator-count pollinator-sighting-reward))
      (discovery-bonus (if is-new-species species-documentation-reward u0))
    )
    (+ (+ (+ base-amount species-bonus) pollinator-bonus) discovery-bonus)
  )
)

(define-private (update-surveyor-stats (surveyor principal) (reward uint) (species-count uint))
  (let
    (
      (current-stats (default-to 
        { total-surveys: u0, species-discovered: u0, total-rewards: u0, reputation-score: u0 }
        (map-get? surveyor-stats surveyor)))
      (new-total-surveys (+ (get total-surveys current-stats) u1))
      (new-total-rewards (+ (get total-rewards current-stats) reward))
      (new-reputation (/ (+ new-total-surveys (/ new-total-rewards u1000000)) u2))
    )
    (map-set surveyor-stats surveyor
      {
        total-surveys: new-total-surveys,
        species-discovered: (+ (get species-discovered current-stats) species-count),
        total-rewards: new-total-rewards,
        reputation-score: new-reputation
      }
    )
  )
)

(define-private (update-roof-biodiversity (roof-id uint) (species-count uint) (pollinator-count uint))
  (let
    (
      (current-score (default-to 
        { total-species: u0, total-pollinators: u0, diversity-index: u0, 
          last-survey: u0, survey-count: u0 }
        (map-get? roof-biodiversity-scores roof-id)))
      (new-total-species (if (> species-count (get total-species current-score)) 
                           species-count 
                           (get total-species current-score)))
      (new-survey-count (+ (get survey-count current-score) u1))
      (new-diversity (calculate-diversity-index new-total-species pollinator-count))
    )
    (map-set roof-biodiversity-scores roof-id
      {
        total-species: new-total-species,
        total-pollinators: (+ (get total-pollinators current-score) pollinator-count),
        diversity-index: new-diversity,
        last-survey: stacks-block-height,
        survey-count: new-survey-count
      }
    )
  )
)

;; Public Functions
(define-public (submit-biodiversity-survey
  (roof-id uint)
  (species-count uint)
  (pollinator-count uint)
  (species-list (string-ascii 500))
  (photo-evidence (string-ascii 200))
)
  (let
    (
      (survey-id (+ (var-get survey-id-nonce) u1))
    )
    (asserts! (> species-count u0) err-invalid-input)
    
    (map-set biodiversity-surveys survey-id
      {
        roof-id: roof-id,
        surveyor: tx-sender,
        survey-date: stacks-block-height,
        species-count: species-count,
        pollinator-count: pollinator-count,
        species-list: species-list,
        photo-evidence: photo-evidence,
        verified: false,
        reward-claimed: false
      }
    )
    
    (var-set survey-id-nonce survey-id)
    (ok survey-id)
  )
)

(define-public (verify-survey (survey-id uint))
  (let
    (
      (survey (unwrap! (map-get? biodiversity-surveys survey-id) err-not-found))
    )
    (asserts! (default-to false (map-get? authorized-verifiers tx-sender)) err-unauthorized)
    (asserts! (not (get verified survey)) err-already-claimed)
    
    (map-set biodiversity-surveys survey-id
      (merge survey { verified: true })
    )
    
    (update-roof-biodiversity 
      (get roof-id survey) 
      (get species-count survey) 
      (get pollinator-count survey))
    
    (ok true)
  )
)

(define-public (claim-survey-reward (survey-id uint))
  (let
    (
      (survey (unwrap! (map-get? biodiversity-surveys survey-id) err-not-found))
      (reward (calculate-survey-reward 
                (get species-count survey) 
                (get pollinator-count survey) 
                false))
    )
    (asserts! (get verified survey) err-unauthorized)
    (asserts! (not (get reward-claimed survey)) err-already-claimed)
    (asserts! (is-eq tx-sender (get surveyor survey)) err-unauthorized)
    
    (map-set biodiversity-surveys survey-id
      (merge survey { reward-claimed: true })
    )
    
    (update-surveyor-stats tx-sender reward (get species-count survey))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward))
    
    (ok reward)
  )
)

(define-public (record-pollinator-visit
  (roof-id uint)
  (pollinator-type (string-ascii 50))
  (visit-count uint)
  (time-of-day uint)
  (weather-conditions (string-ascii 100))
)
  (let
    (
      (visit-id (+ (var-get survey-id-nonce) u1))
    )
    (asserts! (> visit-count u0) err-invalid-input)
    (asserts! (<= time-of-day u2400) err-invalid-input)
    
    (map-set pollinator-visits visit-id
      {
        roof-id: roof-id,
        observer: tx-sender,
        pollinator-type: pollinator-type,
        visit-count: visit-count,
        observation-date: stacks-block-height,
        time-of-day: time-of-day,
        weather-conditions: weather-conditions
      }
    )
    
    (ok visit-id)
  )
)

(define-public (create-bounty
  (title (string-ascii 100))
  (description (string-ascii 300))
  (reward-amount uint)
  (target-species (string-ascii 200))
  (duration-blocks uint)
)
  (let
    (
      (bounty-id (+ (var-get bounty-id-nonce) u1))
    )
    (asserts! (> reward-amount u0) err-invalid-input)
    (asserts! (> duration-blocks u0) err-invalid-input)
    
    (map-set bounty-programs bounty-id
      {
        title: title,
        description: description,
        reward-amount: reward-amount,
        target-species: target-species,
        active: true,
        created-by: tx-sender,
        created-at: stacks-block-height,
        expires-at: (+ stacks-block-height duration-blocks),
        claimed: false
      }
    )
    
    (var-set bounty-id-nonce bounty-id)
    (ok bounty-id)
  )
)

(define-public (claim-bounty (bounty-id uint) (survey-id uint))
  (let
    (
      (bounty (unwrap! (map-get? bounty-programs bounty-id) err-not-found))
      (survey (unwrap! (map-get? biodiversity-surveys survey-id) err-not-found))
    )
    (asserts! (get active bounty) err-bounty-expired)
    (asserts! (< stacks-block-height (get expires-at bounty)) err-bounty-expired)
    (asserts! (not (get claimed bounty)) err-already-claimed)
    (asserts! (get verified survey) err-unauthorized)
    
    (map-set bounty-programs bounty-id
      (merge bounty { claimed: true, active: false })
    )
    
    (ok (get reward-amount bounty))
  )
)

(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-verifiers verifier true)
    (ok true)
  )
)

(define-public (remove-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete authorized-verifiers verifier)
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-survey (survey-id uint))
  (map-get? biodiversity-surveys survey-id)
)

(define-read-only (get-pollinator-visit (visit-id uint))
  (map-get? pollinator-visits visit-id)
)

(define-read-only (get-bounty (bounty-id uint))
  (map-get? bounty-programs bounty-id)
)

(define-read-only (get-roof-biodiversity (roof-id uint))
  (map-get? roof-biodiversity-scores roof-id)
)

(define-read-only (get-surveyor-stats (surveyor principal))
  (map-get? surveyor-stats surveyor)
)

(define-read-only (get-species-record (roof-id uint) (species-name (string-ascii 100)))
  (map-get? species-records { roof-id: roof-id, species-name: species-name })
)

(define-read-only (get-total-rewards-distributed)
  (ok (var-get total-rewards-distributed))
)

(define-read-only (is-authorized-verifier (verifier principal))
  (ok (default-to false (map-get? authorized-verifiers verifier)))
)

(define-read-only (calculate-potential-reward (species-count uint) (pollinator-count uint))
  (ok (calculate-survey-reward species-count pollinator-count false))
)

;; title: biodiversity-survey-bounties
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

