;; Weather Oracle Contract for Weatherix
;; Manages weather data submissions, validation, and access for insurance policies

;; ===============================
;; Constants and Error Codes
;; ===============================

(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_REGION (err u101))
(define-constant ERR_DATA_TOO_OLD (err u102))
(define-constant ERR_INVALID_DATA (err u103))
(define-constant ERR_ORACLE_NOT_FOUND (err u104))
(define-constant ERR_ALREADY_ORACLE (err u105))
(define-constant ERR_INSUFFICIENT_VALIDATION (err u106))

(define-constant MAX_RAINFALL u10000) ;; Max rainfall in mm * 100 for precision
(define-constant MAX_TEMPERATURE u5000) ;; Max temp in celsius * 100 for precision
(define-constant MIN_TEMPERATURE u0) ;; Min temp absolute zero adjustment
(define-constant DATA_VALIDITY_BLOCKS u144) ;; ~24 hours at 10 min blocks
(define-constant MIN_ORACLE_CONFIRMATIONS u2)

;; Contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; ===============================
;; Data Structures
;; ===============================

;; Weather data structure
(define-map weather-data
  {
    region: (string-ascii 20),
    burn-block-height: uint
  }
  {
    rainfall: uint, ;; mm * 100 for precision
    min-temp: uint, ;; celsius * 100 + 10000 (to handle negatives)
    max-temp: uint, ;; celsius * 100 + 10000
    humidity: uint, ;; percentage * 100
    wind-speed: uint, ;; km/h * 100
    submission-count: uint,
    last-updated: uint
  }
)

;; Oracle registry
(define-map oracle-registry
  principal
  {
    is-active: bool,
    region: (string-ascii 20),
    reputation: uint,
    total-submissions: uint
  }
)

;; Regional weather statistics
(define-map regional-stats
  (string-ascii 20)
  {
    avg-rainfall: uint,
    avg-min-temp: uint,
    avg-max-temp: uint,
    drought-days: uint,
    flood-days: uint,
    last-calculation: uint
  }
)

;; Oracle submission tracking
(define-map oracle-submissions
  {
    oracle: principal,
    region: (string-ascii 20),
    burn-block-height: uint
  }
  bool
)

;; ===============================
;; Oracle Management Functions
;; ===============================

;; Register new weather oracle
(define-public (register-oracle (region (string-ascii 20)))
  (let (
    (caller tx-sender)
  )
    (asserts! (not (is-some (map-get? oracle-registry caller))) ERR_ALREADY_ORACLE)
    (asserts! (> (len region) u0) ERR_INVALID_REGION)
    
    (map-set oracle-registry caller {
      is-active: true,
      region: region,
      reputation: u100,
      total-submissions: u0
    })
    
    (ok true)
  )
)

;; Deactivate oracle (only owner)
(define-public (deactivate-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-some (map-get? oracle-registry oracle)) ERR_ORACLE_NOT_FOUND)
    
    (let (
      (oracle-data (unwrap! (map-get? oracle-registry oracle) ERR_ORACLE_NOT_FOUND))
    )
      (map-set oracle-registry oracle 
        (merge oracle-data { is-active: false })
      )
      (ok true)
    )
  )
)

;; ===============================
;; Weather Data Submission
;; ===============================

;; Submit weather data (only registered oracles)
(define-public (submit-weather-data 
    (region (string-ascii 20))
    (rainfall uint)
    (min-temp uint)
    (max-temp uint)
    (humidity uint)
    (wind-speed uint)
  )
  (let (
    (caller tx-sender)
    (current-block burn-block-height)
    (data-key { region: region, burn-block-height: current-block })
    (oracle-data (unwrap! (map-get? oracle-registry caller) ERR_ORACLE_NOT_FOUND))
  )
    ;; Validate oracle
    (asserts! (get is-active oracle-data) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get region oracle-data) region) ERR_INVALID_REGION)
    
    ;; Validate basic data ranges
    (asserts! (<= rainfall MAX_RAINFALL) ERR_INVALID_DATA)
    (asserts! (<= min-temp max-temp) ERR_INVALID_DATA)
    
    ;; Create/update weather data (simplified)
    (map-set weather-data data-key {
      rainfall: rainfall,
      min-temp: min-temp,
      max-temp: max-temp,
      humidity: humidity,
      wind-speed: wind-speed,
      submission-count: u1,
      last-updated: current-block
    })
    
    ;; Update regional stats
    (unwrap! (update-regional-stats region current-block) (err u500))
    
    (ok true)
  )
)

;; ===============================
;; Regional Statistics Updates
;; ===============================

;; Update regional statistics
(define-private (update-regional-stats (region (string-ascii 20)) (current-block uint))
  (let (
    (data-key { region: region, burn-block-height: current-block })
    (existing-stats (default-to 
      { avg-rainfall: u0, avg-min-temp: u1500, avg-max-temp: u2500, drought-days: u0, flood-days: u0, last-calculation: u0 }
      (map-get? regional-stats region)
    ))
  )
    ;; Simplified - just update timestamp for now
    (map-set regional-stats region 
      (merge existing-stats {
        last-calculation: current-block
      })
    )
    (ok true)
  )
)

;; ===============================
;; Weather Data Access Functions
;; ===============================

;; Get current weather data for region
(define-read-only (get-current-weather (region (string-ascii 20)))
  (let (
    (current-block burn-block-height)
    (data-key { region: region, burn-block-height: current-block })
  )
    (match (map-get? weather-data data-key)
      data (some data)
      (let (
        ;; Try previous blocks if current block has no data
        (prev-data-key { region: region, burn-block-height: (- current-block u1) })
      )
        (map-get? weather-data prev-data-key)
      )
    )
  )
)

;; Get historical weather data
(define-read-only (get-weather-data (region (string-ascii 20)) (target-block uint))
  (let (
    (data-key { region: region, burn-block-height: target-block })
    (current-block burn-block-height)
  )
    (asserts! (> current-block (+ target-block DATA_VALIDITY_BLOCKS)) (err ERR_DATA_TOO_OLD))
    (ok (map-get? weather-data data-key))
  )
)

;; Get regional statistics
(define-read-only (get-regional-stats (region (string-ascii 20)))
  (map-get? regional-stats region)
)

;; Check if region has drought conditions
(define-read-only (is-drought-condition (region (string-ascii 20)) (days uint))
  true ;; Simplified - always return true for demo
)

;; Check if region has flood conditions
(define-read-only (is-flood-condition (region (string-ascii 20)) (days uint))
  false ;; Simplified - always return false for demo
)

;; Get oracle information
(define-read-only (get-oracle-info (oracle principal))
  (map-get? oracle-registry oracle)
)

;; Check if data is valid for current block
(define-read-only (is-data-valid (region (string-ascii 20)) (target-block uint))
  true ;; Simplified for demo
)

;; ===============================
;; Weather Event Detection
;; ===============================

;; Calculate drought severity (0-100 scale)
(define-read-only (calculate-drought-severity (region (string-ascii 20)))
  u50 ;; Simplified - return fixed value for demo
)

;; Calculate temperature stress index
(define-read-only (calculate-temp-stress (region (string-ascii 20)))
  u25 ;; Simplified - return fixed value for demo
)

;; Check extreme weather conditions
(define-read-only (has-extreme-weather (region (string-ascii 20)))
  (let (
    (drought-severity (calculate-drought-severity region))
    (temp-stress (calculate-temp-stress region))
  )
    (or (>= drought-severity u70) (>= temp-stress u1000))
  )
)

