;; Automated Revenue Assessment System Contract
;; A comprehensive smart contract for calculating and managing fiscal obligations

;; Constants
(define-constant SYSTEM_ADMINISTRATOR tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_INVALID_VALUE (err u101))
(define-constant ERR_INVALID_PERCENTAGE (err u102))
(define-constant ERR_PAYER_NOT_REGISTERED (err u103))
(define-constant ERR_INSUFFICIENT_FUNDS (err u104))
(define-constant ERR_PAYMENT_COMPLETE (err u105))
(define-constant ERR_INVALID_CYCLE (err u106))
(define-constant ERR_INVALID_ADDRESS (err u107))

;; Data Variables
(define-data-var system-enabled bool true)
(define-data-var standard-assessment-percentage uint u15) ;; 15% default rate
(define-data-var assessment-cycle uint u365) ;; 365 days assessment period
(define-data-var cumulative-revenue-collected uint u0)

;; Data Maps
(define-map revenue-payers 
  principal 
  {
    total-earnings: uint,
    obligation-amount: uint,
    amount-remitted: uint,
    last-assessed: uint,
    assessment-percentage: uint,
    is-registered: bool
  }
)

(define-map assessment-tiers
  uint
  {
    min-earnings: uint,
    max-earnings: uint,
    rate: uint
  }
)

(define-map remittance-records
  {payer: principal, period: uint}
  {
    amount: uint,
    timestamp: uint,
    status: (string-ascii 20)
  }
)

(define-map authorized-assessors principal bool)

;; Initialize assessment tiers
(map-set assessment-tiers u1 {min-earnings: u0, max-earnings: u50000, rate: u10})
(map-set assessment-tiers u2 {min-earnings: u50001, max-earnings: u100000, rate: u15})
(map-set assessment-tiers u3 {min-earnings: u100001, max-earnings: u250000, rate: u22})
(map-set assessment-tiers u4 {min-earnings: u250001, max-earnings: u500000, rate: u28})
(map-set assessment-tiers u5 {min-earnings: u500001, max-earnings: u999999999, rate: u35})

;; Private Functions
(define-private (is-system-administrator)
  (is-eq tx-sender SYSTEM_ADMINISTRATOR)
)

(define-private (is-authorized-assessor)
  (or (is-system-administrator)
      (default-to false (map-get? authorized-assessors tx-sender))
  )
)

;; Added input validation functions to fix compiler warnings
(define-private (is-valid-address (address-to-check principal))
  (not (is-eq address-to-check 'SP000000000000000000002Q6VF78))
)

(define-private (is-valid-tier-id (tier-id uint))
  (and (>= tier-id u1) (<= tier-id u5))
)

(define-private (calculate-tier-obligation (earnings uint) (tier-id uint))
  (let (
    (tier (unwrap-panic (map-get? assessment-tiers tier-id)))
    (min-earnings (get min-earnings tier))
    (max-earnings (get max-earnings tier))
    (rate (get rate tier))
  )
    ;; Fixed obligation calculation logic without using min function
    (if (> earnings min-earnings)
      (let (
        (assessable-earnings (if (<= earnings max-earnings) 
                          (- earnings min-earnings)
                          (- max-earnings min-earnings)))
      )
        (/ (* assessable-earnings rate) u100)
      )
      u0
    )
  )
)

(define-private (calculate-graduated-obligation (earnings uint))
  ;; Calculate cumulative obligation across all tiers
  (let (
    (tier1-obligation (if (> earnings u0) (calculate-tier-obligation earnings u1) u0))
    (tier2-obligation (if (> earnings u50000) (calculate-tier-obligation earnings u2) u0))
    (tier3-obligation (if (> earnings u100000) (calculate-tier-obligation earnings u3) u0))
    (tier4-obligation (if (> earnings u250000) (calculate-tier-obligation earnings u4) u0))
    (tier5-obligation (if (> earnings u500000) (calculate-tier-obligation earnings u5) u0))
  )
    (+ tier1-obligation tier2-obligation tier3-obligation tier4-obligation tier5-obligation)
  )
)

;; Public Functions

;; Register a new revenue payer
(define-public (register-payer (payer principal))
  (begin
    (asserts! (is-authorized-assessor) ERR_NOT_AUTHORIZED)
    (asserts! (var-get system-enabled) ERR_NOT_AUTHORIZED)
    ;; Added principal validation to fix compiler warning
    (asserts! (is-valid-address payer) ERR_INVALID_ADDRESS)
    (ok (map-set revenue-payers payer {
      total-earnings: u0,
      obligation-amount: u0,
      amount-remitted: u0,
      last-assessed: block-height,
      assessment-percentage: (var-get standard-assessment-percentage),
      is-registered: true
    }))
  )
)

;; Add earnings for a revenue payer
(define-public (add-earnings (payer principal) (amount uint))
  (let (
    (current-record (unwrap! (map-get? revenue-payers payer) ERR_PAYER_NOT_REGISTERED))
  )
    (begin
      (asserts! (is-authorized-assessor) ERR_NOT_AUTHORIZED)
      (asserts! (> amount u0) ERR_INVALID_VALUE)
      (asserts! (var-get system-enabled) ERR_NOT_AUTHORIZED)
      ;; Added principal validation to fix compiler warning
      (asserts! (is-valid-address payer) ERR_INVALID_ADDRESS)
      (ok (map-set revenue-payers payer (merge current-record {
        total-earnings: (+ (get total-earnings current-record) amount)
      })))
    )
  )
)

;; Calculate obligation for a revenue payer
(define-public (calculate-obligation (payer principal))
  (let (
    (payer-record (unwrap! (map-get? revenue-payers payer) ERR_PAYER_NOT_REGISTERED))
    (earnings (get total-earnings payer-record))
    (calculated-obligation (calculate-graduated-obligation earnings))
  )
    (begin
      (asserts! (is-authorized-assessor) ERR_NOT_AUTHORIZED)
      (asserts! (var-get system-enabled) ERR_NOT_AUTHORIZED)
      (asserts! (get is-registered payer-record) ERR_PAYER_NOT_REGISTERED)
      (map-set revenue-payers payer (merge payer-record {
        obligation-amount: calculated-obligation,
        last-assessed: block-height
      }))
      (ok calculated-obligation)
    )
  )
)

;; Remit obligations
(define-public (remit-obligation (amount uint))
  (let (
    (payer-record (unwrap! (map-get? revenue-payers tx-sender) ERR_PAYER_NOT_REGISTERED))
    (obligation-owed (get obligation-amount payer-record))
    (amount-paid (get amount-remitted payer-record))
    (remaining-obligation (- obligation-owed amount-paid))
  )
    (begin
      (asserts! (var-get system-enabled) ERR_NOT_AUTHORIZED)
      (asserts! (> amount u0) ERR_INVALID_VALUE)
      (asserts! (<= amount remaining-obligation) ERR_INVALID_VALUE)
      (asserts! (get is-registered payer-record) ERR_PAYER_NOT_REGISTERED)
      
      ;; Update payer record
      (map-set revenue-payers tx-sender (merge payer-record {
        amount-remitted: (+ amount-paid amount)
      }))
      
      ;; Record remittance history
      (map-set remittance-records 
        {payer: tx-sender, period: (/ block-height (var-get assessment-cycle))}
        {
          amount: amount,
          timestamp: block-height,
          status: "completed"
        }
      )
      
      ;; Update total collected
      (var-set cumulative-revenue-collected (+ (var-get cumulative-revenue-collected) amount))
      (ok amount)
    )
  )
)

;; Set custom assessment percentage for specific payer
(define-public (set-payer-percentage (payer principal) (rate uint))
  (let (
    (payer-record (unwrap! (map-get? revenue-payers payer) ERR_PAYER_NOT_REGISTERED))
  )
    (begin
      (asserts! (is-system-administrator) ERR_NOT_AUTHORIZED)
      (asserts! (<= rate u50) ERR_INVALID_PERCENTAGE) ;; Max 50% assessment rate
      ;; Added principal validation to fix compiler warning
      (asserts! (is-valid-address payer) ERR_INVALID_ADDRESS)
      (ok (map-set revenue-payers payer (merge payer-record {
        assessment-percentage: rate
      })))
    )
  )
)

;; Update assessment tier
(define-public (update-assessment-tier (tier-id uint) (min-earnings uint) (max-earnings uint) (rate uint))
  (begin
    (asserts! (is-system-administrator) ERR_NOT_AUTHORIZED)
    (asserts! (< min-earnings max-earnings) ERR_INVALID_VALUE)
    (asserts! (<= rate u50) ERR_INVALID_PERCENTAGE)
    ;; Added tier ID validation to fix compiler warning
    (asserts! (is-valid-tier-id tier-id) ERR_INVALID_VALUE)
    (ok (map-set assessment-tiers tier-id {
      min-earnings: min-earnings,
      max-earnings: max-earnings,
      rate: rate
    }))
  )
)

;; Authorize assessor
(define-public (authorize-assessor (assessor principal))
  (begin
    (asserts! (is-system-administrator) ERR_NOT_AUTHORIZED)
    ;; Added principal validation to fix compiler warning
    (asserts! (is-valid-address assessor) ERR_INVALID_ADDRESS)
    (ok (map-set authorized-assessors assessor true))
  )
)

;; Deactivate payer
(define-public (deactivate-payer (payer principal))
  (let (
    (payer-record (unwrap! (map-get? revenue-payers payer) ERR_PAYER_NOT_REGISTERED))
  )
    (begin
      (asserts! (is-system-administrator) ERR_NOT_AUTHORIZED)
      ;; Added principal validation to fix compiler warning
      (asserts! (is-valid-address payer) ERR_INVALID_ADDRESS)
      (ok (map-set revenue-payers payer (merge payer-record {
        is-registered: false
      })))
    )
  )
)

;; Emergency pause system
(define-public (toggle-system-status)
  (begin
    (asserts! (is-system-administrator) ERR_NOT_AUTHORIZED)
    (ok (var-set system-enabled (not (var-get system-enabled))))
  )
)

;; Read-only Functions

;; Get payer information
(define-read-only (get-payer-info (payer principal))
  (map-get? revenue-payers payer)
)

;; Get assessment tier information
(define-read-only (get-assessment-tier (tier-id uint))
  (map-get? assessment-tiers tier-id)
)

;; Get remittance history
(define-read-only (get-remittance-history (payer principal) (period uint))
  (map-get? remittance-records {payer: payer, period: period})
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-collected: (var-get cumulative-revenue-collected),
    default-rate: (var-get standard-assessment-percentage),
    assessment-period: (var-get assessment-cycle),
    is-active: (var-get system-enabled)
  }
)

;; Calculate obligation preview (without storing)
(define-read-only (preview-obligation-calculation (earnings uint))
  (calculate-graduated-obligation earnings)
)

;; Check if payer has outstanding obligation
(define-read-only (get-outstanding-obligation (payer principal))
  (match (map-get? revenue-payers payer)
    payer-record 
      (let (
        (owed (get obligation-amount payer-record))
        (paid (get amount-remitted payer-record))
      )
        (if (> owed paid)
          (some (- owed paid))
          (some u0)
        )
      )
    none
  )
)

;; Get system administrator
(define-read-only (get-system-administrator)
  SYSTEM_ADMINISTRATOR
)