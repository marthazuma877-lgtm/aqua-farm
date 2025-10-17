;; AquaFarm - Investment Pool Contract
;; Manages investments, tokenization, and profit distribution for fish farms

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u200))
(define-constant ERR_FARM_NOT_FOUND (err u201))
(define-constant ERR_INSUFFICIENT_FUNDS (err u202))
(define-constant ERR_INVALID_INVESTMENT (err u203))
(define-constant ERR_POOL_NOT_FOUND (err u204))
(define-constant ERR_NO_TOKENS (err u205))
(define-constant ERR_DISTRIBUTION_FAILED (err u206))
(define-constant ERR_WITHDRAWAL_FAILED (err u207))
(define-constant ERR_POOL_CLOSED (err u208))
(define-constant ERR_MINIMUM_INVESTMENT (err u209))

;; Investment constants
(define-constant MINIMUM_INVESTMENT u1000000) ;; 1 STX minimum
(define-constant MAX_INVESTORS_PER_FARM u100)
(define-constant TOKENIZATION_PRECISION u1000000) ;; 6 decimal places

;; Data Variables
(define-data-var next-pool-id uint u1)
(define-data-var total-pools uint u0)
(define-data-var total-investments uint u0)
(define-data-var total-invested-amount uint u0)

;; Investment pool data structure
(define-map investment-pools
  { pool-id: uint }
  {
    farm-id: uint,
    pool-creator: principal,
    target-amount: uint,
    current-amount: uint,
    total-tokens-issued: uint,
    investor-count: uint,
    pool-status: uint, ;; 0=open, 1=funded, 2=closed
    creation-block: uint,
    last-update-block: uint,
    total-distributions: uint,
    total-distributed-amount: uint
  }
)

;; Investor positions in each pool
(define-map investor-positions
  { pool-id: uint, investor: principal }
  {
    investment-amount: uint,
    token-balance: uint,
    investment-block: uint,
    total-distributions-received: uint,
    last-distribution-block: uint
  }
)

;; Pool investor list (track all investors per pool)
(define-map pool-investors
  { pool-id: uint }
  { investors: (list 100 principal) }
)

;; Investor portfolio (track all pools an investor is in)
(define-map investor-portfolio
  { investor: principal }
  { pool-ids: (list 50 uint) }
)

;; Profit distribution records
(define-map profit-distributions
  { pool-id: uint, distribution-id: uint }
  {
    total-profit: uint,
    distribution-per-token: uint,
    distribution-block: uint,
    source: (string-ascii 50),
    processed-investors: uint
  }
)

;; Track distribution count per pool
(define-map pool-distribution-count
  { pool-id: uint }
  { count: uint }
)

;; Withdrawal requests
(define-map withdrawal-requests
  { pool-id: uint, investor: principal, request-id: uint }
  {
    token-amount: uint,
    request-block: uint,
    status: uint ;; 0=pending, 1=approved, 2=rejected
  }
)

;; Track withdrawal request count per investor per pool
(define-map withdrawal-request-count
  { pool-id: uint, investor: principal }
  { count: uint }
)

;; Private Functions

;; Calculate token amount based on investment
(define-private (calculate-tokens (investment-amount uint) (pool-target uint))
  (/ (* investment-amount TOKENIZATION_PRECISION) pool-target)
)

;; Get investor list for a pool
(define-private (get-pool-investor-list (pool-id uint))
  (default-to (list) (get investors (map-get? pool-investors { pool-id: pool-id })))
)

;; Add investor to pool
(define-private (add-investor-to-pool (pool-id uint) (investor principal))
  (let ((current-list (get-pool-investor-list pool-id)))
    (if (is-none (index-of current-list investor))
        (map-set pool-investors
          { pool-id: pool-id }
          { investors: (unwrap! (as-max-len? (append current-list investor) u100) false) }
        )
        true
    )
  )
)

;; Get investor's pool list
(define-private (get-investor-pool-list (investor principal))
  (default-to (list) (get pool-ids (map-get? investor-portfolio { investor: investor })))
)

;; Add pool to investor's portfolio
(define-private (add-pool-to-investor (investor principal) (pool-id uint))
  (let ((current-list (get-investor-pool-list investor)))
    (if (is-none (index-of current-list pool-id))
        (map-set investor-portfolio
          { investor: investor }
          { pool-ids: (unwrap! (as-max-len? (append current-list pool-id) u50) false) }
        )
        true
    )
  )
)

;; Calculate distribution amount for an investor
(define-private (calculate-distribution-amount (token-balance uint) (distribution-per-token uint))
  (/ (* token-balance distribution-per-token) TOKENIZATION_PRECISION)
)

;; Validate investment amount
(define-private (validate-investment-amount (amount uint) (pool-target uint) (current-amount uint))
  (and
    (>= amount MINIMUM_INVESTMENT)
    (<= (+ current-amount amount) pool-target)
    (> amount u0)
  )
)

;; Public Functions

;; Create investment pool for a farm
(define-public (create-investment-pool (farm-id uint) (target-amount uint))
  (let ((pool-id (var-get next-pool-id)))
    ;; Validate target amount
    (asserts! (> target-amount u0) ERR_INVALID_INVESTMENT)
    
    ;; Create pool
    (map-set investment-pools
      { pool-id: pool-id }
      {
        farm-id: farm-id,
        pool-creator: tx-sender,
        target-amount: target-amount,
        current-amount: u0,
        total-tokens-issued: u0,
        investor-count: u0,
        pool-status: u0, ;; Open
        creation-block: stacks-block-height,
        last-update-block: stacks-block-height,
        total-distributions: u0,
        total-distributed-amount: u0
      }
    )
    
    ;; Initialize counters
    (map-set pool-distribution-count { pool-id: pool-id } { count: u0 })
    
    ;; Update global counters
    (var-set next-pool-id (+ pool-id u1))
    (var-set total-pools (+ (var-get total-pools) u1))
    
    (ok pool-id)
  )
)

;; Make an investment in a pool
(define-public (invest-in-pool (pool-id uint) (investment-amount uint))
  (let ((pool-data (unwrap! (map-get? investment-pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
        (existing-position (map-get? investor-positions { pool-id: pool-id, investor: tx-sender }))
        (token-amount (calculate-tokens investment-amount (get target-amount pool-data))))
    
    ;; Validate pool is open
    (asserts! (is-eq (get pool-status pool-data) u0) ERR_POOL_CLOSED)
    
    ;; Validate investment
    (asserts! (validate-investment-amount investment-amount (get target-amount pool-data) (get current-amount pool-data)) ERR_INVALID_INVESTMENT)
    
    ;; Transfer STX from investor to contract
    (try! (stx-transfer? investment-amount tx-sender (as-contract tx-sender)))
    
    ;; Update or create investor position
    (match existing-position
      position
      ;; Update existing position
      (map-set investor-positions
        { pool-id: pool-id, investor: tx-sender }
        {
          investment-amount: (+ (get investment-amount position) investment-amount),
          token-balance: (+ (get token-balance position) token-amount),
          investment-block: (get investment-block position),
          total-distributions-received: (get total-distributions-received position),
          last-distribution-block: (get last-distribution-block position)
        }
      )
      ;; Create new position
      (begin
        (map-set investor-positions
          { pool-id: pool-id, investor: tx-sender }
          {
            investment-amount: investment-amount,
            token-balance: token-amount,
            investment-block: stacks-block-height,
            total-distributions-received: u0,
            last-distribution-block: u0
          }
        )
        ;; Add investor to pool and pool to investor portfolio
        (add-investor-to-pool pool-id tx-sender)
        (add-pool-to-investor tx-sender pool-id)
        ;; Update investor count
        (map-set investment-pools
          { pool-id: pool-id }
          (merge pool-data { investor-count: (+ (get investor-count pool-data) u1) })
        )
      )
    )
    
    ;; Update pool totals
    (map-set investment-pools
      { pool-id: pool-id }
      (merge pool-data {
        current-amount: (+ (get current-amount pool-data) investment-amount),
        total-tokens-issued: (+ (get total-tokens-issued pool-data) token-amount),
        last-update-block: stacks-block-height,
        pool-status: (if (>= (+ (get current-amount pool-data) investment-amount) (get target-amount pool-data)) u1 u0)
      })
    )
    
    ;; Update global counters
    (var-set total-investments (+ (var-get total-investments) u1))
    (var-set total-invested-amount (+ (var-get total-invested-amount) investment-amount))
    
    (ok token-amount)
  )
)

;; Distribute profits to token holders
(define-public (distribute-profits (pool-id uint) (profit-amount uint) (source (string-ascii 50)))
  (let ((pool-data (unwrap! (map-get? investment-pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
        (distribution-count (default-to u0 (get count (map-get? pool-distribution-count { pool-id: pool-id }))))
        (distribution-per-token (if (> (get total-tokens-issued pool-data) u0)
                                   (/ (* profit-amount TOKENIZATION_PRECISION) (get total-tokens-issued pool-data))
                                   u0)))
    
    ;; Only pool creator or contract owner can distribute profits
    (asserts! (or (is-eq tx-sender (get pool-creator pool-data)) (is-eq tx-sender CONTRACT_OWNER)) ERR_NOT_AUTHORIZED)
    
    ;; Validate profit amount
    (asserts! (> profit-amount u0) ERR_INVALID_INVESTMENT)
    
    ;; Pool must have tokens issued
    (asserts! (> (get total-tokens-issued pool-data) u0) ERR_NO_TOKENS)
    
    ;; Record distribution
    (map-set profit-distributions
      { pool-id: pool-id, distribution-id: distribution-count }
      {
        total-profit: profit-amount,
        distribution-per-token: distribution-per-token,
        distribution-block: stacks-block-height,
        source: source,
        processed-investors: u0
      }
    )
    
    ;; Update pool statistics
    (map-set investment-pools
      { pool-id: pool-id }
      (merge pool-data {
        total-distributions: (+ (get total-distributions pool-data) u1),
        total-distributed-amount: (+ (get total-distributed-amount pool-data) profit-amount),
        last-update-block: stacks-block-height
      })
    )
    
    ;; Update distribution count
    (map-set pool-distribution-count { pool-id: pool-id } { count: (+ distribution-count u1) })
    
    (ok distribution-per-token)
  )
)

;; Claim distribution for an investor
(define-public (claim-distribution (pool-id uint) (distribution-id uint))
  (let ((position (unwrap! (map-get? investor-positions { pool-id: pool-id, investor: tx-sender }) ERR_NO_TOKENS))
        (distribution (unwrap! (map-get? profit-distributions { pool-id: pool-id, distribution-id: distribution-id }) ERR_DISTRIBUTION_FAILED))
        (distribution-amount (calculate-distribution-amount (get token-balance position) (get distribution-per-token distribution))))
    
    ;; Validate distribution amount
    (asserts! (> distribution-amount u0) ERR_INVALID_INVESTMENT)
    
    ;; Transfer distribution to investor
    (try! (as-contract (stx-transfer? distribution-amount tx-sender tx-sender)))
    
    ;; Update investor position
    (map-set investor-positions
      { pool-id: pool-id, investor: tx-sender }
      (merge position {
        total-distributions-received: (+ (get total-distributions-received position) distribution-amount),
        last-distribution-block: stacks-block-height
      })
    )
    
    (ok distribution-amount)
  )
)

;; Request withdrawal of investment tokens
(define-public (request-withdrawal (pool-id uint) (token-amount uint))
  (let ((position (unwrap! (map-get? investor-positions { pool-id: pool-id, investor: tx-sender }) ERR_NO_TOKENS))
        (request-count (default-to u0 (get count (map-get? withdrawal-request-count { pool-id: pool-id, investor: tx-sender })))))
    
    ;; Validate token amount
    (asserts! (<= token-amount (get token-balance position)) ERR_NO_TOKENS)
    (asserts! (> token-amount u0) ERR_INVALID_INVESTMENT)
    
    ;; Create withdrawal request
    (map-set withdrawal-requests
      { pool-id: pool-id, investor: tx-sender, request-id: request-count }
      {
        token-amount: token-amount,
        request-block: stacks-block-height,
        status: u0 ;; Pending
      }
    )
    
    ;; Update request count
    (map-set withdrawal-request-count 
      { pool-id: pool-id, investor: tx-sender } 
      { count: (+ request-count u1) }
    )
    
    (ok request-count)
  )
)

;; Close investment pool
(define-public (close-pool (pool-id uint))
  (let ((pool-data (unwrap! (map-get? investment-pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND)))
    ;; Only pool creator can close
    (asserts! (is-eq tx-sender (get pool-creator pool-data)) ERR_NOT_AUTHORIZED)
    
    ;; Update pool status to closed
    (map-set investment-pools
      { pool-id: pool-id }
      (merge pool-data {
        pool-status: u2, ;; Closed
        last-update-block: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Read-only Functions

;; Get pool information
(define-read-only (get-pool-info (pool-id uint))
  (map-get? investment-pools { pool-id: pool-id })
)

;; Get investor position
(define-read-only (get-investor-position (pool-id uint) (investor principal))
  (map-get? investor-positions { pool-id: pool-id, investor: investor })
)

;; Get pool investors
(define-read-only (get-pool-investors (pool-id uint))
  (map-get? pool-investors { pool-id: pool-id })
)

;; Get investor portfolio
(define-read-only (get-investor-portfolio (investor principal))
  (map-get? investor-portfolio { investor: investor })
)

;; Get distribution record
(define-read-only (get-distribution-record (pool-id uint) (distribution-id uint))
  (map-get? profit-distributions { pool-id: pool-id, distribution-id: distribution-id })
)

;; Get withdrawal request
(define-read-only (get-withdrawal-request (pool-id uint) (investor principal) (request-id uint))
  (map-get? withdrawal-requests { pool-id: pool-id, investor: investor, request-id: request-id })
)

;; Get pool statistics
(define-read-only (get-pool-statistics)
  {
    total-pools: (var-get total-pools),
    total-investments: (var-get total-investments),
    total-invested-amount: (var-get total-invested-amount),
    next-pool-id: (var-get next-pool-id)
  }
)

;; Calculate investor's total investment value
(define-read-only (calculate-investor-value (pool-id uint) (investor principal))
  (match (map-get? investor-positions { pool-id: pool-id, investor: investor })
    position
    (some {
      investment-amount: (get investment-amount position),
      token-balance: (get token-balance position),
      distributions-received: (get total-distributions-received position)
    })
    none
  )
)

;; Check if pool is accepting investments
(define-read-only (is-pool-accepting-investments (pool-id uint))
  (match (map-get? investment-pools { pool-id: pool-id })
    pool-data
    (and 
      (is-eq (get pool-status pool-data) u0)
      (< (get current-amount pool-data) (get target-amount pool-data))
      (< (get investor-count pool-data) MAX_INVESTORS_PER_FARM)
    )
    false
  )
)

;; title: investment-pool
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

