;; AquaFarm - Farm Registry Contract
;; Manages fish farm registration, operator verification, and farm data

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_FARM_NOT_FOUND (err u101))
(define-constant ERR_FARM_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_FARM_DATA (err u103))
(define-constant ERR_FARM_NOT_ACTIVE (err u104))
(define-constant ERR_INSUFFICIENT_CAPACITY (err u105))
(define-constant ERR_INVALID_STATUS (err u106))

;; Farm status constants
(define-constant STATUS_PENDING u0)
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_HARVESTING u2)
(define-constant STATUS_CLOSED u3)

;; Data Variables
(define-data-var next-farm-id uint u1)
(define-data-var total-registered-farms uint u0)
(define-data-var total-active-farms uint u0)

;; Farm data structure
(define-map farms
  { farm-id: uint }
  {
    operator: principal,
    farm-name: (string-ascii 64),
    location: (string-ascii 100),
    fish-species: (string-ascii 32),
    capacity-tons: uint,
    investment-goal: uint,
    current-funding: uint,
    status: uint,
    registration-block: uint,
    last-update-block: uint,
    harvest-count: uint,
    total-harvested-tons: uint
  }
)

;; Operator to farm mapping (allows multiple farms per operator)
(define-map operator-farms
  { operator: principal }
  { farm-ids: (list 10 uint) }
)

;; Farm status history
(define-map farm-status-history
  { farm-id: uint, update-id: uint }
  {
    previous-status: uint,
    new-status: uint,
    update-block: uint,
    notes: (string-ascii 100)
  }
)

;; Track status update count per farm
(define-map farm-update-count
  { farm-id: uint }
  { count: uint }
)

;; Farm harvest records
(define-map farm-harvests
  { farm-id: uint, harvest-id: uint }
  {
    harvest-tons: uint,
    harvest-date: uint,
    revenue-amount: uint,
    quality-grade: (string-ascii 10)
  }
)

;; Track harvest count per farm
(define-map farm-harvest-count
  { farm-id: uint }
  { count: uint }
)

;; Private Functions

;; Validate farm registration data
(define-private (validate-farm-data (farm-name (string-ascii 64)) (location (string-ascii 100)) 
                                   (fish-species (string-ascii 32)) (capacity-tons uint) (investment-goal uint))
  (and 
    (> (len farm-name) u0)
    (> (len location) u0)
    (> (len fish-species) u0)
    (> capacity-tons u0)
    (> investment-goal u0)
    (<= capacity-tons u10000) ;; Max 10,000 tons capacity
    (<= investment-goal u100000000) ;; Max 100M STX investment goal
  )
)

;; Get operator's farm list
(define-private (get-operator-farm-list (operator principal))
  (default-to (list) (get farm-ids (map-get? operator-farms { operator: operator })))
)

;; Add farm to operator's list
(define-private (add-farm-to-operator (operator principal) (farm-id uint))
  (let ((current-list (get-operator-farm-list operator)))
    (map-set operator-farms 
      { operator: operator }
      { farm-ids: (unwrap! (as-max-len? (append current-list farm-id) u10) false) }
    )
  )
)

;; Validate status transition
(define-private (is-valid-status-transition (current-status uint) (new-status uint))
  (or
    ;; From pending to active
    (and (is-eq current-status STATUS_PENDING) (is-eq new-status STATUS_ACTIVE))
    ;; From active to harvesting
    (and (is-eq current-status STATUS_ACTIVE) (is-eq new-status STATUS_HARVESTING))
    ;; From harvesting back to active
    (and (is-eq current-status STATUS_HARVESTING) (is-eq new-status STATUS_ACTIVE))
    ;; From active or harvesting to closed
    (and (or (is-eq current-status STATUS_ACTIVE) (is-eq current-status STATUS_HARVESTING)) 
         (is-eq new-status STATUS_CLOSED))
  )
)

;; Public Functions

;; Register a new fish farm
(define-public (register-farm (farm-name (string-ascii 64)) (location (string-ascii 100))
                             (fish-species (string-ascii 32)) (capacity-tons uint) (investment-goal uint))
  (let ((farm-id (var-get next-farm-id)))
    (asserts! (validate-farm-data farm-name location fish-species capacity-tons investment-goal) ERR_INVALID_FARM_DATA)
    
    ;; Create farm record
    (map-set farms
      { farm-id: farm-id }
      {
        operator: tx-sender,
        farm-name: farm-name,
        location: location,
        fish-species: fish-species,
        capacity-tons: capacity-tons,
        investment-goal: investment-goal,
        current-funding: u0,
        status: STATUS_PENDING,
        registration-block: stacks-block-height,
        last-update-block: stacks-block-height,
        harvest-count: u0,
        total-harvested-tons: u0
      }
    )
    
    ;; Add to operator's farm list
    (add-farm-to-operator tx-sender farm-id)
    
    ;; Initialize status history
    (map-set farm-status-history
      { farm-id: farm-id, update-id: u0 }
      {
        previous-status: u999, ;; Special value for initial registration
        new-status: STATUS_PENDING,
        update-block: stacks-block-height,
        notes: "Farm registered"
      }
    )
    
    ;; Initialize counters
    (map-set farm-update-count { farm-id: farm-id } { count: u1 })
    (map-set farm-harvest-count { farm-id: farm-id } { count: u0 })
    
    ;; Update global counters
    (var-set next-farm-id (+ farm-id u1))
    (var-set total-registered-farms (+ (var-get total-registered-farms) u1))
    
    (ok farm-id)
  )
)

;; Update farm status
(define-public (update-farm-status (farm-id uint) (new-status uint) (notes (string-ascii 100)))
  (let ((farm-data (unwrap! (map-get? farms { farm-id: farm-id }) ERR_FARM_NOT_FOUND))
        (current-status (get status farm-data))
        (update-count (default-to u0 (get count (map-get? farm-update-count { farm-id: farm-id })))))
    
    ;; Only farm operator can update status
    (asserts! (is-eq tx-sender (get operator farm-data)) ERR_NOT_AUTHORIZED)
    
    ;; Validate status transition
    (asserts! (is-valid-status-transition current-status new-status) ERR_INVALID_STATUS)
    
    ;; Update farm status
    (map-set farms 
      { farm-id: farm-id }
      (merge farm-data { 
        status: new-status, 
        last-update-block: stacks-block-height 
      })
    )
    
    ;; Record status change in history
    (map-set farm-status-history
      { farm-id: farm-id, update-id: update-count }
      {
        previous-status: current-status,
        new-status: new-status,
        update-block: stacks-block-height,
        notes: notes
      }
    )
    
    ;; Update counters
    (map-set farm-update-count { farm-id: farm-id } { count: (+ update-count u1) })
    
    ;; Update active farms count
    (if (and (is-eq current-status STATUS_PENDING) (is-eq new-status STATUS_ACTIVE))
        (var-set total-active-farms (+ (var-get total-active-farms) u1))
        (if (and (is-eq current-status STATUS_ACTIVE) (is-eq new-status STATUS_CLOSED))
            (var-set total-active-farms (- (var-get total-active-farms) u1))
            true
        )
    )
    
    (ok true)
  )
)

;; Record harvest data
(define-public (record-harvest (farm-id uint) (harvest-tons uint) (revenue-amount uint) (quality-grade (string-ascii 10)))
  (let ((farm-data (unwrap! (map-get? farms { farm-id: farm-id }) ERR_FARM_NOT_FOUND))
        (harvest-count (default-to u0 (get count (map-get? farm-harvest-count { farm-id: farm-id })))))
    
    ;; Only farm operator can record harvests
    (asserts! (is-eq tx-sender (get operator farm-data)) ERR_NOT_AUTHORIZED)
    
    ;; Farm must be in harvesting status
    (asserts! (is-eq (get status farm-data) STATUS_HARVESTING) ERR_FARM_NOT_ACTIVE)
    
    ;; Validate harvest data
    (asserts! (and (> harvest-tons u0) (> revenue-amount u0) (> (len quality-grade) u0)) ERR_INVALID_FARM_DATA)
    
    ;; Record harvest
    (map-set farm-harvests
      { farm-id: farm-id, harvest-id: harvest-count }
      {
        harvest-tons: harvest-tons,
        harvest-date: stacks-block-height,
        revenue-amount: revenue-amount,
        quality-grade: quality-grade
      }
    )
    
    ;; Update farm totals
    (map-set farms
      { farm-id: farm-id }
      (merge farm-data {
        harvest-count: (+ (get harvest-count farm-data) u1),
        total-harvested-tons: (+ (get total-harvested-tons farm-data) harvest-tons),
        last-update-block: stacks-block-height
      })
    )
    
    ;; Update harvest count
    (map-set farm-harvest-count { farm-id: farm-id } { count: (+ harvest-count u1) })
    
    (ok true)
  )
)

;; Update farm funding (called by investment contract)
(define-public (update-farm-funding (farm-id uint) (funding-amount uint))
  (let ((farm-data (unwrap! (map-get? farms { farm-id: farm-id }) ERR_FARM_NOT_FOUND)))
    ;; This function should be called by the investment contract
    ;; For now, allowing any caller for simplicity
    
    ;; Update funding amount
    (map-set farms
      { farm-id: farm-id }
      (merge farm-data { 
        current-funding: (+ (get current-funding farm-data) funding-amount),
        last-update-block: stacks-block-height 
      })
    )
    
    (ok true)
  )
)

;; Read-only Functions

;; Get farm information
(define-read-only (get-farm-info (farm-id uint))
  (map-get? farms { farm-id: farm-id })
)

;; Get farms by operator
(define-read-only (get-operator-farms (operator principal))
  (map-get? operator-farms { operator: operator })
)

;; Get farm status history
(define-read-only (get-farm-status-history (farm-id uint) (update-id uint))
  (map-get? farm-status-history { farm-id: farm-id, update-id: update-id })
)

;; Get harvest record
(define-read-only (get-harvest-record (farm-id uint) (harvest-id uint))
  (map-get? farm-harvests { farm-id: farm-id, harvest-id: harvest-id })
)

;; Get next farm ID
(define-read-only (get-next-farm-id)
  (var-get next-farm-id)
)

;; Get total statistics
(define-read-only (get-farm-statistics)
  {
    total-registered: (var-get total-registered-farms),
    total-active: (var-get total-active-farms),
    next-id: (var-get next-farm-id)
  }
)

;; Verify if principal is a farm operator
(define-read-only (is-farm-operator (operator principal) (farm-id uint))
  (match (map-get? farms { farm-id: farm-id })
    farm-data (is-eq operator (get operator farm-data))
    false
  )
)

;; Check if farm is active and accepting investments
(define-read-only (is-farm-accepting-investments (farm-id uint))
  (match (map-get? farms { farm-id: farm-id })
    farm-data (and 
      (or (is-eq (get status farm-data) STATUS_PENDING) (is-eq (get status farm-data) STATUS_ACTIVE))
      (< (get current-funding farm-data) (get investment-goal farm-data))
    )
    false
  )
)

;; title: farm-registry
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

