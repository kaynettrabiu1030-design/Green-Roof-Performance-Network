;; Roof Asset Registry Contract
;; Map green roofs with area, substrate depth, plant species, and drainage

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))

;; Data Variables
(define-data-var roof-id-nonce uint u0)

;; Data Maps
(define-map roof-assets
  uint
  {
    owner: principal,
    location: (string-ascii 100),
    area-sqm: uint,
    substrate-depth-cm: uint,
    plant-species: (string-ascii 200),
    drainage-type: (string-ascii 50),
    installation-date: uint,
    active: bool,
    certified: bool
  }
)

(define-map owner-roofs
  principal
  (list 50 uint)
)

(define-map roof-metadata
  uint
  {
    irrigation-system: (string-ascii 50),
    maintenance-schedule: (string-ascii 100),
    biodiversity-score: uint,
    last-inspection: uint
  }
)

(define-map authorized-inspectors principal bool)

;; Private Functions
(define-private (add-roof-to-owner (roof-id uint) (owner principal))
  (let
    (
      (current-roofs (default-to (list) (map-get? owner-roofs owner)))
    )
    (map-set owner-roofs owner (unwrap-panic (as-max-len? (append current-roofs roof-id) u50)))
  )
)

;; Public Functions
(define-public (register-roof
  (location (string-ascii 100))
  (area-sqm uint)
  (substrate-depth-cm uint)
  (plant-species (string-ascii 200))
  (drainage-type (string-ascii 50))
  (installation-date uint)
)
  (let
    (
      (roof-id (+ (var-get roof-id-nonce) u1))
    )
    (asserts! (> area-sqm u0) err-invalid-input)
    (asserts! (> substrate-depth-cm u0) err-invalid-input)
    
    (map-set roof-assets roof-id
      {
        owner: tx-sender,
        location: location,
        area-sqm: area-sqm,
        substrate-depth-cm: substrate-depth-cm,
        plant-species: plant-species,
        drainage-type: drainage-type,
        installation-date: installation-date,
        active: true,
        certified: false
      }
    )
    
    (add-roof-to-owner roof-id tx-sender)
    (var-set roof-id-nonce roof-id)
    (ok roof-id)
  )
)

(define-public (update-roof-metadata
  (roof-id uint)
  (irrigation-system (string-ascii 50))
  (maintenance-schedule (string-ascii 100))
  (biodiversity-score uint)
)
  (let
    (
      (roof (unwrap! (map-get? roof-assets roof-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner roof)) err-unauthorized)
    
    (map-set roof-metadata roof-id
      {
        irrigation-system: irrigation-system,
        maintenance-schedule: maintenance-schedule,
        biodiversity-score: biodiversity-score,
        last-inspection: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (certify-roof (roof-id uint))
  (let
    (
      (roof (unwrap! (map-get? roof-assets roof-id) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) 
                  (default-to false (map-get? authorized-inspectors tx-sender))) 
              err-unauthorized)
    
    (map-set roof-assets roof-id
      (merge roof { certified: true })
    )
    (ok true)
  )
)

(define-public (deactivate-roof (roof-id uint))
  (let
    (
      (roof (unwrap! (map-get? roof-assets roof-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner roof)) err-unauthorized)
    
    (map-set roof-assets roof-id
      (merge roof { active: false })
    )
    (ok true)
  )
)

(define-public (transfer-roof (roof-id uint) (new-owner principal))
  (let
    (
      (roof (unwrap! (map-get? roof-assets roof-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner roof)) err-unauthorized)
    (asserts! (get active roof) err-invalid-input)
    
    (map-set roof-assets roof-id
      (merge roof { owner: new-owner })
    )
    (add-roof-to-owner roof-id new-owner)
    (ok true)
  )
)

(define-public (add-inspector (inspector principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-inspectors inspector true)
    (ok true)
  )
)

(define-public (remove-inspector (inspector principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete authorized-inspectors inspector)
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-roof-details (roof-id uint))
  (map-get? roof-assets roof-id)
)

(define-read-only (get-roof-metadata (roof-id uint))
  (map-get? roof-metadata roof-id)
)

(define-read-only (get-owner-roofs (owner principal))
  (map-get? owner-roofs owner)
)

(define-read-only (get-total-roofs)
  (ok (var-get roof-id-nonce))
)

(define-read-only (is-roof-certified (roof-id uint))
  (match (map-get? roof-assets roof-id)
    roof (ok (get certified roof))
    err-not-found
  )
)

(define-read-only (is-roof-active (roof-id uint))
  (match (map-get? roof-assets roof-id)
    roof (ok (get active roof))
    err-not-found
  )
)

(define-read-only (is-authorized-inspector (inspector principal))
  (ok (default-to false (map-get? authorized-inspectors inspector)))
)

;; title: roof-asset-registry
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

