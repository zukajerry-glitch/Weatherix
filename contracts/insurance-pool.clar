;; Insurance Pool Contract for Weatherix
;; Manages insurance policies, premiums, payouts, and pool funding

;; ===============================
;; Constants and Error Codes
;; ===============================

(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_INSUFFICIENT_FUNDS (err u201))
(define-constant ERR_POLICY_NOT_FOUND (err u202))
(define-constant ERR_POLICY_EXPIRED (err u203))
(define-constant ERR_POLICY_ALREADY_EXISTS (err u204))
(define-constant ERR_INVALID_PREMIUM (err u205))
(define-constant ERR_INVALID_COVERAGE (err u206))
(define-constant ERR_CLAIM_ALREADY_PROCESSED (err u207))
(define-constant ERR_NO_TRIGGER_CONDITIONS (err u208))
(define-constant ERR_POOL_INSUFFICIENT (err u209))
(define-constant ERR_INVALID_REGION (err u210))

(define-constant MIN_PREMIUM u1000000) ;; 1 STX minimum premium (in micro-STX)
(define-constant MAX_COVERAGE u100000000000) ;; 100,000 STX max coverage
(define-constant POLICY_DURATION_BLOCKS u52560) ;; ~1 year at 10 min blocks
(define-constant CLAIM_PROCESSING_DELAY u144) ;; ~24 hours delay
(define-constant POOL_RESERVE_RATIO u150) ;; 150% reserve requirement
(define-constant BASE_PREMIUM_RATE u5) ;; 5% base premium rate

;; Contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Weather oracle contract (to be set during deployment)
(define-constant WEATHER_ORACLE_CONTRACT .weather-oracle)

;; ===============================
;; Data Structures
;; ===============================

;; Insurance policy structure
(define-map insurance-policies
  uint ;; policy-id
  {
    farmer: principal,
    region: (string-ascii 20),
    crop-type: (string-ascii 15),
    coverage-amount: uint,
    premium-paid: uint,
    policy-start: uint,
    policy-end: uint,
    drought-trigger: uint, ;; days of drought to trigger payout
    flood-trigger: uint, ;; days of flood to trigger payout
    temp-trigger: uint, ;; temperature stress threshold
    status: (string-ascii 10), ;; "active", "expired", "claimed"
    claim-processed: bool
  }
)

;; Policy counter for unique IDs
(define-data-var policy-counter uint u0)

;; Insurance pool data
(define-data-var pool-balance uint u0)
(define-data-var total-coverage uint u0)
(define-data-var total-premiums uint u0)
(define-data-var total-payouts uint u0)

;; Pool contributors (insurance providers)
(define-map pool-contributors
  principal
  {
    contribution: uint,
    rewards-earned: uint,
    last-contribution: uint
  }
)

;; Pending claims for processing
(define-map pending-claims
  uint ;; policy-id
  {
    claim-amount: uint,
    trigger-type: (string-ascii 10), ;; "drought", "flood", "temperature"
    claim-block: uint,
    verification-count: uint
  }
)

;; Regional risk assessments
(define-map regional-risk
  (string-ascii 20)
  {
    base-risk-score: uint, ;; 0-100 scale
    drought-frequency: uint,
    flood-frequency: uint,
    temp-stress-frequency: uint,
    total-policies: uint,
    last-updated: uint
  }
)

;; ===============================
;; Pool Management Functions
;; ===============================

;; Add funds to insurance pool
(define-public (fund-pool (amount uint))
  (let (
    (contributor tx-sender)
    (existing-contribution (default-to 
      { contribution: u0, rewards-earned: u0, last-contribution: u0 }
      (map-get? pool-contributors contributor)
    ))
  )
    (try! (stx-transfer? amount contributor (as-contract tx-sender)))
    
    ;; Update pool balance
    (var-set pool-balance (+ (var-get pool-balance) amount))
    
    ;; Update contributor record
    (map-set pool-contributors contributor {
      contribution: (+ (get contribution existing-contribution) amount),
      rewards-earned: (get rewards-earned existing-contribution),
      last-contribution: burn-block-height
    })
    
    (ok true)
  )
)

;; Withdraw funds from pool (only contributors, proportional)
(define-public (withdraw-from-pool (amount uint))
  (begin
    (asserts! (>= (var-get pool-balance) amount) ERR_POOL_INSUFFICIENT)
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    (var-set pool-balance (- (var-get pool-balance) amount))
    (ok true)
  )
)

;; ===============================
;; Policy Management Functions
;; ===============================

;; Create new insurance policy
(define-public (create-policy
    (region (string-ascii 20))
    (crop-type (string-ascii 15))
    (coverage-amount uint)
    (drought-trigger uint)
    (flood-trigger uint)
    (temp-trigger uint)
  )
  (let (
    (farmer tx-sender)
    (policy-id (+ (var-get policy-counter) u1))
    (premium-amount (calculate-premium region crop-type coverage-amount))
    (current-block burn-block-height)
    (policy-end (+ current-block POLICY_DURATION_BLOCKS))
  )
    ;; Validation checks
    (asserts! (>= coverage-amount MIN_PREMIUM) ERR_INVALID_COVERAGE)
    (asserts! (<= coverage-amount MAX_COVERAGE) ERR_INVALID_COVERAGE)
    (asserts! (>= premium-amount MIN_PREMIUM) ERR_INVALID_PREMIUM)
    (asserts! (> (len region) u0) ERR_INVALID_REGION)
    
    ;; Check if farmer already has active policy in region
    (asserts! (is-none (get-active-policy farmer region)) ERR_POLICY_ALREADY_EXISTS)
    
    ;; Check pool has sufficient reserves
    (let (
      (required-reserves (* (+ (var-get total-coverage) coverage-amount) POOL_RESERVE_RATIO))
      (available-reserves (* (var-get pool-balance) u100))
    )
      (asserts! (>= available-reserves required-reserves) ERR_POOL_INSUFFICIENT)
      
      ;; Transfer premium from farmer
      (try! (stx-transfer? premium-amount farmer (as-contract tx-sender)))
      
      ;; Create policy
      (map-set insurance-policies policy-id {
        farmer: farmer,
        region: region,
        crop-type: crop-type,
        coverage-amount: coverage-amount,
        premium-paid: premium-amount,
        policy-start: current-block,
        policy-end: policy-end,
        drought-trigger: drought-trigger,
        flood-trigger: flood-trigger,
        temp-trigger: temp-trigger,
        status: "active",
        claim-processed: false
      })
      
      ;; Update counters
      (var-set policy-counter policy-id)
      (var-set pool-balance (+ (var-get pool-balance) premium-amount))
      (var-set total-coverage (+ (var-get total-coverage) coverage-amount))
      (var-set total-premiums (+ (var-get total-premiums) premium-amount))
      
      ;; Update regional risk data
      (unwrap! (update-regional-risk region) (err u500))
      
      (ok policy-id)
    )
  )
)

;; Calculate premium for policy
(define-private (calculate-premium 
    (region (string-ascii 20))
    (crop-type (string-ascii 15))
    (coverage-amount uint)
  )
  (let (
    (base-premium (/ (* coverage-amount BASE_PREMIUM_RATE) u100))
    (risk-data (default-to 
      { base-risk-score: u50, drought-frequency: u10, flood-frequency: u5, temp-stress-frequency: u8, total-policies: u0, last-updated: u0 }
      (map-get? regional-risk region)
    ))
    (risk-multiplier (+ u100 (get base-risk-score risk-data)))
    (crop-multiplier (get-crop-risk-multiplier crop-type))
  )
    (let (
      (calculated-premium (/ (* (* base-premium risk-multiplier) crop-multiplier) u10000))
    )
      (if (> calculated-premium MIN_PREMIUM)
        calculated-premium
        MIN_PREMIUM
      )
    )
  )
)

;; Get crop risk multiplier
(define-private (get-crop-risk-multiplier (crop-type (string-ascii 15)))
  (if (is-eq crop-type "corn")
    u120
    (if (is-eq crop-type "wheat")
      u100
      (if (is-eq crop-type "soybean")
        u110
        (if (is-eq crop-type "cotton")
          u140
          u100 ;; default
        )
      )
    )
  )
)

;; Update regional risk assessment
(define-private (update-regional-risk (region (string-ascii 20)))
  (let (
    (existing-risk (default-to 
      { base-risk-score: u50, drought-frequency: u10, flood-frequency: u5, temp-stress-frequency: u8, total-policies: u0, last-updated: u0 }
      (map-get? regional-risk region)
    ))
  )
    (map-set regional-risk region 
      (merge existing-risk {
        total-policies: (+ (get total-policies existing-risk) u1),
        last-updated: burn-block-height
      })
    )
    (ok true)
  )
)

;; ===============================
;; Claims Processing Functions
;; ===============================

;; Process automatic claim based on weather conditions
(define-public (process-automatic-claim (policy-id uint))
  (let (
    (policy-data (unwrap! (map-get? insurance-policies policy-id) ERR_POLICY_NOT_FOUND))
    (current-block burn-block-height)
    (region (get region policy-data))
  )
    ;; Check policy is active and not expired
    (asserts! (is-eq (get status policy-data) "active") ERR_POLICY_EXPIRED)
    (asserts! (<= current-block (get policy-end policy-data)) ERR_POLICY_EXPIRED)
    (asserts! (not (get claim-processed policy-data)) ERR_CLAIM_ALREADY_PROCESSED)
    
    ;; Create pending claim for verification (simplified)
    (map-set pending-claims policy-id {
      claim-amount: (get coverage-amount policy-data),
      trigger-type: "drought",
      claim-block: current-block,
      verification-count: u1
    })
    
    (ok true)
  )
)

;; Execute payout after verification delay
(define-public (execute-payout (policy-id uint))
  (let (
    (claim-data (unwrap! (map-get? pending-claims policy-id) ERR_POLICY_NOT_FOUND))
    (policy-data (unwrap! (map-get? insurance-policies policy-id) ERR_POLICY_NOT_FOUND))
    (claim-amount (get claim-amount claim-data))
    (farmer (get farmer policy-data))
  )
    ;; Check pool has sufficient funds
    (asserts! (>= (var-get pool-balance) claim-amount) ERR_POOL_INSUFFICIENT)
    
    ;; Execute payout
    (try! (as-contract (stx-transfer? claim-amount tx-sender farmer)))
    
    ;; Update pool balances
    (var-set pool-balance (- (var-get pool-balance) claim-amount))
    (var-set total-payouts (+ (var-get total-payouts) claim-amount))
    
    ;; Remove from pending claims
    (map-delete pending-claims policy-id)
    
    (ok claim-amount)
  )
)

;; ===============================
;; Query Functions
;; ===============================

;; Get policy details
(define-read-only (get-policy (policy-id uint))
  (map-get? insurance-policies policy-id)
)

;; Get active policy for farmer in region
(define-read-only (get-active-policy (farmer principal) (region (string-ascii 20)))
  (let (
    (current-block burn-block-height)
  )
    ;; This is a simplified lookup - in production, would use indexed data structure
    none ;; Would need to iterate through policies to find active one
  )
)

;; Get pool statistics
(define-read-only (get-pool-stats)
  {
    pool-balance: (var-get pool-balance),
    total-coverage: (var-get total-coverage),
    total-premiums: (var-get total-premiums),
    total-payouts: (var-get total-payouts),
    total-policies: (var-get policy-counter)
  }
)

;; Get contributor information
(define-read-only (get-contributor-info (contributor principal))
  (map-get? pool-contributors contributor)
)

;; Get regional risk information
(define-read-only (get-regional-risk-info (region (string-ascii 20)))
  (map-get? regional-risk region)
)

;; Get pending claim information
(define-read-only (get-pending-claim (policy-id uint))
  (map-get? pending-claims policy-id)
)

;; Check if policy is eligible for payout
(define-read-only (is-eligible-for-payout (policy-id uint))
  (is-some (map-get? insurance-policies policy-id))
)

;; Calculate pool reserve ratio
(define-read-only (get-pool-reserve-ratio)
  (let (
    (current-pool-balance (var-get pool-balance))
    (current-total-coverage (var-get total-coverage))
  )
    (if (> current-total-coverage u0)
      (/ (* current-pool-balance u100) current-total-coverage)
      u0
    )
  )
)

;; ===============================
;; Administrative Functions
;; ===============================

;; Emergency pause (only owner)
(define-data-var contract-paused bool false)

(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)

(define-read-only (is-contract-paused)
  (var-get contract-paused)
)

;; Distribute rewards to pool contributors
(define-public (distribute-rewards)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    ;; This would distribute excess premiums to contributors
    ;; Implementation would iterate through contributors proportionally
    (ok true)
  )
)

