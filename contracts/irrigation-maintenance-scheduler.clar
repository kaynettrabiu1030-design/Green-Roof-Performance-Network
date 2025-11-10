;; Irrigation Maintenance Scheduler Contract
;; Auto-trigger watering or plant replacement based on moisture and health data

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-unauthorized (err u302))
(define-constant err-invalid-input (err u303))
(define-constant err-already-scheduled (err u304))

;; Thresholds
(define-constant critical-moisture-threshold u20) ;; 20% moisture
(define-constant low-moisture-threshold u40) ;; 40% moisture
(define-constant min-health-score u50) ;; Below 50 requires action

;; Data Variables
(define-data-var maintenance-id-nonce uint u0)
(define-data-var schedule-id-nonce uint u0)

;; Data Maps
(define-map moisture-readings
  { roof-id: uint, timestamp: uint }
  {
    moisture-level: uint,
    sensor-id: (string-ascii 50),
    zone: (string-ascii 50),
    recorded-by: principal
  }
)

(define-map plant-health
  { roof-id: uint, zone: (string-ascii 50) }
  {
    health-score: uint,
    last-assessment: uint,
    requires-replacement: bool,
    species-status: (string-ascii 100)
  }
)

(define-map irrigation-schedules
  uint
  {
    roof-id: uint,
    zone: (string-ascii 50),
    frequency-days: uint,
    duration-minutes: uint,
    next-irrigation: uint,
    active: bool,
    auto-trigger: bool
  }
)

(define-map maintenance-tasks
  uint
  {
    roof-id: uint,
    task-type: (string-ascii 50),
    priority: uint,
    scheduled-date: uint,
    completed: bool,
    assigned-to: (optional principal),
    notes: (string-ascii 200)
  }
)

(define-map roof-maintenance-history
  uint
  (list 100 uint)
)

(define-map authorized-maintainers principal bool)

;; Private Functions
(define-private (should-trigger-irrigation (moisture-level uint))
  (<= moisture-level low-moisture-threshold)
)

(define-private (is-critical-moisture (moisture-level uint))
  (<= moisture-level critical-moisture-threshold)
)

(define-private (calculate-priority (moisture-level uint) (health-score uint))
  (if (or (is-critical-moisture moisture-level) (< health-score min-health-score))
    u1  ;; High priority
    (if (should-trigger-irrigation moisture-level)
      u2  ;; Medium priority
      u3  ;; Low priority
    )
  )
)

(define-private (add-task-to-history (roof-id uint) (task-id uint))
  (let
    (
      (current-history (default-to (list) (map-get? roof-maintenance-history roof-id)))
    )
    (map-set roof-maintenance-history roof-id 
      (unwrap-panic (as-max-len? (append current-history task-id) u100)))
  )
)

;; Public Functions
(define-public (record-moisture-reading
  (roof-id uint)
  (moisture-level uint)
  (sensor-id (string-ascii 50))
  (zone (string-ascii 50))
)
  (begin
    (asserts! (<= moisture-level u100) err-invalid-input)
    
    (map-set moisture-readings { roof-id: roof-id, timestamp: stacks-block-height }
      {
        moisture-level: moisture-level,
        sensor-id: sensor-id,
        zone: zone,
        recorded-by: tx-sender
      }
    )
    
    ;; Auto-trigger irrigation if needed
    (if (should-trigger-irrigation moisture-level)
      (begin
        (try! (create-maintenance-task 
                roof-id 
                "irrigation" 
                (calculate-priority moisture-level u100)
                stacks-block-height
                "Auto-triggered: Low moisture detected"))
        (ok true)
      )
      (ok true)
    )
  )
)

(define-public (assess-plant-health
  (roof-id uint)
  (zone (string-ascii 50))
  (health-score uint)
  (species-status (string-ascii 100))
)
  (begin
    (asserts! (<= health-score u100) err-invalid-input)
    
    (map-set plant-health { roof-id: roof-id, zone: zone }
      {
        health-score: health-score,
        last-assessment: stacks-block-height,
        requires-replacement: (< health-score min-health-score),
        species-status: species-status
      }
    )
    
    ;; Auto-create replacement task if health is poor
    (if (< health-score min-health-score)
      (begin
        (try! (create-maintenance-task 
                roof-id 
                "plant-replacement" 
                u1
                stacks-block-height
                "Auto-triggered: Poor plant health detected"))
        (ok true)
      )
      (ok true)
    )
  )
)

(define-public (create-irrigation-schedule
  (roof-id uint)
  (zone (string-ascii 50))
  (frequency-days uint)
  (duration-minutes uint)
  (auto-trigger bool)
)
  (let
    (
      (schedule-id (+ (var-get schedule-id-nonce) u1))
      (next-irrigation (+ stacks-block-height (* frequency-days u144))) ;; Assuming ~144 blocks per day
    )
    (asserts! (> frequency-days u0) err-invalid-input)
    (asserts! (> duration-minutes u0) err-invalid-input)
    
    (map-set irrigation-schedules schedule-id
      {
        roof-id: roof-id,
        zone: zone,
        frequency-days: frequency-days,
        duration-minutes: duration-minutes,
        next-irrigation: next-irrigation,
        active: true,
        auto-trigger: auto-trigger
      }
    )
    
    (var-set schedule-id-nonce schedule-id)
    (ok schedule-id)
  )
)

(define-public (create-maintenance-task
  (roof-id uint)
  (task-type (string-ascii 50))
  (priority uint)
  (scheduled-date uint)
  (notes (string-ascii 200))
)
  (let
    (
      (task-id (+ (var-get maintenance-id-nonce) u1))
    )
    (asserts! (and (>= priority u1) (<= priority u3)) err-invalid-input)
    
    (map-set maintenance-tasks task-id
      {
        roof-id: roof-id,
        task-type: task-type,
        priority: priority,
        scheduled-date: scheduled-date,
        completed: false,
        assigned-to: none,
        notes: notes
      }
    )
    
    (add-task-to-history roof-id task-id)
    (var-set maintenance-id-nonce task-id)
    (ok task-id)
  )
)

(define-public (assign-task (task-id uint) (maintainer principal))
  (let
    (
      (task (unwrap! (map-get? maintenance-tasks task-id) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner)
                  (default-to false (map-get? authorized-maintainers tx-sender)))
              err-unauthorized)
    
    (map-set maintenance-tasks task-id
      (merge task { assigned-to: (some maintainer) })
    )
    (ok true)
  )
)

(define-public (complete-task (task-id uint))
  (let
    (
      (task (unwrap! (map-get? maintenance-tasks task-id) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner)
                  (is-eq (some tx-sender) (get assigned-to task))
                  (default-to false (map-get? authorized-maintainers tx-sender)))
              err-unauthorized)
    
    (map-set maintenance-tasks task-id
      (merge task { completed: true })
    )
    (ok true)
  )
)

(define-public (update-schedule (schedule-id uint) (active bool))
  (let
    (
      (schedule (unwrap! (map-get? irrigation-schedules schedule-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set irrigation-schedules schedule-id
      (merge schedule { active: active })
    )
    (ok true)
  )
)

(define-public (authorize-maintainer (maintainer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-maintainers maintainer true)
    (ok true)
  )
)

(define-public (revoke-maintainer (maintainer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete authorized-maintainers maintainer)
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-moisture-reading (roof-id uint) (timestamp uint))
  (map-get? moisture-readings { roof-id: roof-id, timestamp: timestamp })
)

(define-read-only (get-plant-health (roof-id uint) (zone (string-ascii 50)))
  (map-get? plant-health { roof-id: roof-id, zone: zone })
)

(define-read-only (get-irrigation-schedule (schedule-id uint))
  (map-get? irrigation-schedules schedule-id)
)

(define-read-only (get-maintenance-task (task-id uint))
  (map-get? maintenance-tasks task-id)
)

(define-read-only (get-maintenance-history (roof-id uint))
  (map-get? roof-maintenance-history roof-id)
)

(define-read-only (is-authorized-maintainer (maintainer principal))
  (ok (default-to false (map-get? authorized-maintainers maintainer)))
)

(define-read-only (get-total-tasks)
  (ok (var-get maintenance-id-nonce))
)

(define-read-only (get-total-schedules)
  (ok (var-get schedule-id-nonce))
)

;; title: irrigation-maintenance-scheduler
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

