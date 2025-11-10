;; Thermal Performance Oracle Contract
;; Calculate cooling benefit from temperature sensors and energy savings

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-invalid-reading (err u204))

;; Conversion factors
(define-constant kwh-per-degree-celsius u100) ;; Simplified energy savings per degree
(define-constant credit-multiplier u10)

;; Data Variables
(define-data-var reading-id-nonce uint u0)
(define-data-var min-temperature uint u0)
(define-data-var max-temperature uint u500) ;; 50.0 degrees in tenths

;; Data Maps
(define-map temperature-readings
  uint
  {
    roof-id: uint,
    ambient-temp: uint,
    roof-surface-temp: uint,
    indoor-temp: uint,
    timestamp: uint,
    sensor-id: (string-ascii 50),
    verified: bool
  }
)

(define-map roof-performance
  uint
  {
    total-readings: uint,
    avg-temp-reduction: uint,
    total-energy-saved: uint,
    cooling-credits-earned: uint,
    last-updated: uint,
    performance-score: uint
  }
)

(define-map energy-savings
  { roof-id: uint, period: uint }
  {
    kwh-saved: uint,
    cost-savings: uint,
    carbon-offset: uint
  }
)

(define-map authorized-sensors (string-ascii 50) bool)

;; Private Functions
(define-private (calculate-temp-reduction (ambient uint) (roof-surface uint))
  (if (> ambient roof-surface)
    (- ambient roof-surface)
    u0
  )
)

(define-private (calculate-energy-savings (temp-reduction uint) (area-sqm uint))
  (* (* temp-reduction area-sqm) kwh-per-degree-celsius)
)

(define-private (calculate-cooling-credits (energy-saved uint))
  (/ energy-saved credit-multiplier)
)

(define-private (update-performance-stats (roof-id uint) (temp-reduction uint) (energy-saved uint))
  (let
    (
      (current-performance (default-to 
        { total-readings: u0, avg-temp-reduction: u0, total-energy-saved: u0, 
          cooling-credits-earned: u0, last-updated: u0, performance-score: u0 }
        (map-get? roof-performance roof-id)
      ))
      (new-total-readings (+ (get total-readings current-performance) u1))
      (new-total-energy (+ (get total-energy-saved current-performance) energy-saved))
      (new-avg-reduction (/ (+ (* (get avg-temp-reduction current-performance) 
                                 (get total-readings current-performance)) 
                              temp-reduction) 
                           new-total-readings))
      (new-credits (+ (get cooling-credits-earned current-performance) 
                     (calculate-cooling-credits energy-saved)))
      (new-score (/ (+ new-avg-reduction (/ new-credits u100)) u2))
    )
    (map-set roof-performance roof-id
      {
        total-readings: new-total-readings,
        avg-temp-reduction: new-avg-reduction,
        total-energy-saved: new-total-energy,
        cooling-credits-earned: new-credits,
        last-updated: stacks-block-height,
        performance-score: new-score
      }
    )
  )
)

;; Public Functions
(define-public (submit-temperature-reading
  (roof-id uint)
  (ambient-temp uint)
  (roof-surface-temp uint)
  (indoor-temp uint)
  (sensor-id (string-ascii 50))
)
  (let
    (
      (reading-id (+ (var-get reading-id-nonce) u1))
      (temp-reduction (calculate-temp-reduction ambient-temp roof-surface-temp))
    )
    (asserts! (default-to false (map-get? authorized-sensors sensor-id)) err-unauthorized)
    (asserts! (and (>= ambient-temp (var-get min-temperature)) 
                   (<= ambient-temp (var-get max-temperature))) err-invalid-reading)
    (asserts! (and (>= roof-surface-temp (var-get min-temperature)) 
                   (<= roof-surface-temp (var-get max-temperature))) err-invalid-reading)
    
    (map-set temperature-readings reading-id
      {
        roof-id: roof-id,
        ambient-temp: ambient-temp,
        roof-surface-temp: roof-surface-temp,
        indoor-temp: indoor-temp,
        timestamp: stacks-block-height,
        sensor-id: sensor-id,
        verified: false
      }
    )
    
    (var-set reading-id-nonce reading-id)
    (ok reading-id)
  )
)

(define-public (verify-reading (reading-id uint))
  (let
    (
      (reading (unwrap! (map-get? temperature-readings reading-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set temperature-readings reading-id
      (merge reading { verified: true })
    )
    (ok true)
  )
)

(define-public (calculate-and-record-savings
  (roof-id uint)
  (reading-id uint)
  (roof-area-sqm uint)
)
  (let
    (
      (reading (unwrap! (map-get? temperature-readings reading-id) err-not-found))
      (temp-reduction (calculate-temp-reduction 
                       (get ambient-temp reading) 
                       (get roof-surface-temp reading)))
      (energy-saved (calculate-energy-savings temp-reduction roof-area-sqm))
    )
    (asserts! (get verified reading) err-unauthorized)
    (asserts! (is-eq (get roof-id reading) roof-id) err-invalid-input)
    
    (update-performance-stats roof-id temp-reduction energy-saved)
    (ok energy-saved)
  )
)

(define-public (record-period-savings
  (roof-id uint)
  (period uint)
  (kwh-saved uint)
  (cost-savings uint)
  (carbon-offset uint)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> kwh-saved u0) err-invalid-input)
    
    (map-set energy-savings { roof-id: roof-id, period: period }
      {
        kwh-saved: kwh-saved,
        cost-savings: cost-savings,
        carbon-offset: carbon-offset
      }
    )
    (ok true)
  )
)

(define-public (authorize-sensor (sensor-id (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-sensors sensor-id true)
    (ok true)
  )
)

(define-public (revoke-sensor (sensor-id (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete authorized-sensors sensor-id)
    (ok true)
  )
)

(define-public (update-temperature-bounds (min-temp uint) (max-temp uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (< min-temp max-temp) err-invalid-input)
    (var-set min-temperature min-temp)
    (var-set max-temperature max-temp)
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-temperature-reading (reading-id uint))
  (map-get? temperature-readings reading-id)
)

(define-read-only (get-roof-performance (roof-id uint))
  (map-get? roof-performance roof-id)
)

(define-read-only (get-period-savings (roof-id uint) (period uint))
  (map-get? energy-savings { roof-id: roof-id, period: period })
)

(define-read-only (get-total-readings)
  (ok (var-get reading-id-nonce))
)

(define-read-only (is-sensor-authorized (sensor-id (string-ascii 50)))
  (ok (default-to false (map-get? authorized-sensors sensor-id)))
)

(define-read-only (get-temperature-bounds)
  (ok { min: (var-get min-temperature), max: (var-get max-temperature) })
)

(define-read-only (calculate-potential-savings (temp-reduction uint) (area-sqm uint))
  (ok (calculate-energy-savings temp-reduction area-sqm))
)

;; title: thermal-performance-oracle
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

