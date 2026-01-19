;; Healthcare Fundraising Platform Smart Contract
;; A decentralized medical crowdfunding platform enabling transparent healthcare fundraising
;; with automated fund distribution, contributor tracking, medical verification workflows,
;; and refund mechanisms for unsuccessful campaigns

;; Error constants for access control and validation
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-CAMPAIGN-NOT-FOUND (err u101))
(define-constant ERR-CAMPAIGN-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-GOAL-AMOUNT (err u103))
(define-constant ERR-INVALID-DURATION (err u104))
(define-constant ERR-CAMPAIGN-EXPIRED (err u105))
(define-constant ERR-CAMPAIGN-NOT-ACTIVE (err u106))
(define-constant ERR-INSUFFICIENT-FUNDS (err u107))
(define-constant ERR-INVALID-AMOUNT (err u108))
(define-constant ERR-WITHDRAWAL-NOT-ALLOWED (err u109))
(define-constant ERR-REFUND-NOT-AVAILABLE (err u110))
(define-constant ERR-ALREADY-CONTRIBUTED (err u111))
(define-constant ERR-NO-CONTRIBUTION-FOUND (err u112))
(define-constant ERR-GOAL-ALREADY-REACHED (err u113))
(define-constant ERR-INVALID-VERIFICATION-STATUS (err u114))
(define-constant ERR-INVALID-STRING-INPUT (err u115))

;; Platform administrator address
(define-constant contract-owner tx-sender)

;; Campaign funding constraints
(define-constant minimum-campaign-goal u1000000)
(define-constant maximum-campaign-goal u1000000000000)
(define-constant minimum-campaign-duration u144)
(define-constant maximum-campaign-duration u144000)

;; Campaign status indicators
(define-constant campaign-active u1)
(define-constant campaign-fully-funded u2)
(define-constant campaign-deadline-passed u3)
(define-constant campaign-terminated u4)

;; Medical verification states
(define-constant medical-verification-pending u1)
(define-constant medical-verification-approved u2)
(define-constant medical-verification-rejected u3)

;; Main campaign data storage with comprehensive metadata
(define-map medical-campaigns 
  { campaign-identifier: uint }
  {
    campaign-owner: principal,
    campaign-title: (string-ascii 100),
    medical-description: (string-ascii 500),
    funding-goal: uint,
    current-funding: uint,
    campaign-start-height: uint,
    campaign-end-height: uint,
    campaign-status: uint,
    medical-verification-status: uint,
    total-contributors: uint,
    total-withdrawals: uint
  }
)

;; Individual donation records for transparency and refund processing
(define-map campaign-contributions
  { campaign-identifier: uint, contributor: principal }
  { contribution-amount: uint, contribution-height: uint }
)

;; Track campaigns created by each user
(define-map user-created-campaigns
  { campaign-creator: principal }
  { created-campaign-list: (list 50 uint) }
)

;; Aggregate contributor statistics across the platform
(define-map contributor-statistics
  { contributor: principal }
  { total-contributed: uint, total-campaigns-backed: uint }
)

;; Platform-wide state management
(define-data-var platform-total-campaigns uint u0)
(define-data-var platform-total-raised uint u0)
(define-data-var platform-fee-percentage uint u250)
(define-data-var campaign-id-counter uint u1)
(define-data-var platform-event-counter uint u0)

;; Validates that campaign title is within acceptable length
(define-private (validate-title-length (title-input (string-ascii 100)))
  (let ((title-length (len title-input)))
    (and (> title-length u0) (<= title-length u100))
  )
)

;; Validates that medical description is within acceptable length
(define-private (validate-description-length (description-input (string-ascii 500)))
  (let ((description-length (len description-input)))
    (and (> description-length u0) (<= description-length u500))
  )
)

;; Verifies campaign exists in storage
(define-private (verify-campaign-exists (campaign-identifier uint))
  (is-some (map-get? medical-campaigns { campaign-identifier: campaign-identifier }))
)

;; Creates a new medical fundraising campaign with validation
(define-public (launch-medical-campaign 
    (campaign-title (string-ascii 100))
    (medical-description (string-ascii 500))
    (funding-goal uint)
    (campaign-duration uint))
  (let (
    (new-campaign-id (var-get campaign-id-counter))
    (block-height-now block-height)
  )
    ;; Validate string inputs meet requirements
    (asserts! (validate-title-length campaign-title) ERR-INVALID-STRING-INPUT)
    (asserts! (validate-description-length medical-description) ERR-INVALID-STRING-INPUT)
    
    ;; Validate funding parameters are within bounds
    (asserts! (>= funding-goal minimum-campaign-goal) ERR-INVALID-GOAL-AMOUNT)
    (asserts! (<= funding-goal maximum-campaign-goal) ERR-INVALID-GOAL-AMOUNT)
    (asserts! (>= campaign-duration minimum-campaign-duration) ERR-INVALID-DURATION)
    (asserts! (<= campaign-duration maximum-campaign-duration) ERR-INVALID-DURATION)
    
    ;; Verify campaign ID is unique
    (asserts! (is-none (map-get? medical-campaigns { campaign-identifier: new-campaign-id })) 
              ERR-CAMPAIGN-ALREADY-EXISTS)
    
    ;; Store new campaign data
    (map-set medical-campaigns 
      { campaign-identifier: new-campaign-id }
      {
        campaign-owner: tx-sender,
        campaign-title: campaign-title,
        medical-description: medical-description,
        funding-goal: funding-goal,
        current-funding: u0,
        campaign-start-height: block-height-now,
        campaign-end-height: (+ block-height-now campaign-duration),
        campaign-status: campaign-active,
        medical-verification-status: medical-verification-pending,
        total-contributors: u0,
        total-withdrawals: u0
      }
    )
    
    ;; Add campaign to creator's portfolio
    (let (
      (creator-existing-campaigns (default-to (list) 
        (get created-campaign-list (map-get? user-created-campaigns { campaign-creator: tx-sender }))))
    )
      (map-set user-created-campaigns
        { campaign-creator: tx-sender }
        { created-campaign-list: (unwrap! (as-max-len? (append creator-existing-campaigns new-campaign-id) u50)
                                ERR-INVALID-AMOUNT) }
      )
    )
    
    ;; Increment platform counters
    (var-set platform-total-campaigns (+ (var-get platform-total-campaigns) u1))
    (var-set campaign-id-counter (+ new-campaign-id u1))
    
    (ok new-campaign-id)
  )
)

;; Contribute funds to an active medical campaign
(define-public (contribute-to-campaign (campaign-identifier uint) (contribution-amount uint))
  (let (
    (campaign-data (unwrap! (map-get? medical-campaigns { campaign-identifier: campaign-identifier }) 
                      ERR-CAMPAIGN-NOT-FOUND))
    (existing-contribution (map-get? campaign-contributions 
                          { campaign-identifier: campaign-identifier, contributor: tx-sender }))
  )
    ;; Validate contribution eligibility
    (asserts! (verify-campaign-exists campaign-identifier) ERR-CAMPAIGN-NOT-FOUND)
    (asserts! (> contribution-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (is-eq (get campaign-status campaign-data) campaign-active) ERR-CAMPAIGN-NOT-ACTIVE)
    (asserts! (<= block-height (get campaign-end-height campaign-data)) ERR-CAMPAIGN-EXPIRED)
    (asserts! (< (get current-funding campaign-data) (get funding-goal campaign-data)) 
              ERR-GOAL-ALREADY-REACHED)
    
    ;; Transfer contribution to contract
    (try! (stx-transfer? contribution-amount tx-sender (as-contract tx-sender)))
    
    ;; Update campaign financial state
    (let (
      (updated-total-funding (+ (get current-funding campaign-data) contribution-amount))
      (is-first-time-contributor (is-none existing-contribution))
      (new-contributor-count (if is-first-time-contributor 
                               (+ (get total-contributors campaign-data) u1)
                               (get total-contributors campaign-data)))
    )
      
      ;; Update campaign with new funding totals
      (map-set medical-campaigns
        { campaign-identifier: campaign-identifier }
        (merge campaign-data {
          current-funding: updated-total-funding,
          total-contributors: new-contributor-count,
          campaign-status: (if (>= updated-total-funding (get funding-goal campaign-data))
                    campaign-fully-funded
                    campaign-active)
        })
      )
      
      ;; Record or update individual contribution
      (map-set campaign-contributions
        { campaign-identifier: campaign-identifier, contributor: tx-sender }
        {
          contribution-amount: (+ contribution-amount (default-to u0 
                   (get contribution-amount existing-contribution))),
          contribution-height: block-height
        }
      )
      
      ;; Update contributor's lifetime statistics
      (let (
        (contributor-stats (default-to { total-contributed: u0, total-campaigns-backed: u0 }
                    (map-get? contributor-statistics { contributor: tx-sender })))
      )
        (map-set contributor-statistics
          { contributor: tx-sender }
          {
            total-contributed: (+ (get total-contributed contributor-stats) contribution-amount),
            total-campaigns-backed: (if is-first-time-contributor
                              (+ (get total-campaigns-backed contributor-stats) u1)
                              (get total-campaigns-backed contributor-stats))
          }
        )
      )
      
      ;; Update platform-wide statistics
      (var-set platform-total-raised (+ (var-get platform-total-raised) contribution-amount))
      
      (ok updated-total-funding)
    )
  )
)

;; Withdraw raised funds from campaign (beneficiary only)
(define-public (withdraw-campaign-funds (campaign-identifier uint) (withdrawal-amount uint))
  (let (
    (campaign-data (unwrap! (map-get? medical-campaigns { campaign-identifier: campaign-identifier }) 
                      ERR-CAMPAIGN-NOT-FOUND))
  )
    ;; Validate withdrawal authorization and conditions
    (asserts! (verify-campaign-exists campaign-identifier) ERR-CAMPAIGN-NOT-FOUND)
    (asserts! (is-eq tx-sender (get campaign-owner campaign-data)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> withdrawal-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= (get current-funding campaign-data) withdrawal-amount) ERR-INSUFFICIENT-FUNDS)
    (asserts! (or (is-eq (get campaign-status campaign-data) campaign-fully-funded)
                  (is-eq (get medical-verification-status campaign-data) medical-verification-approved))
              ERR-WITHDRAWAL-NOT-ALLOWED)
    
    ;; Calculate platform fee and net withdrawal amount
    (let (
      (calculated-platform-fee (/ (* withdrawal-amount (var-get platform-fee-percentage)) u10000))
      (beneficiary-net-amount (- withdrawal-amount calculated-platform-fee))
    )
      
      ;; Transfer net amount to campaign beneficiary
      (try! (as-contract (stx-transfer? beneficiary-net-amount tx-sender (get campaign-owner campaign-data))))
      
      ;; Transfer platform fee to contract owner
      (try! (as-contract (stx-transfer? calculated-platform-fee tx-sender contract-owner)))
      
      ;; Update campaign withdrawal records
      (map-set medical-campaigns
        { campaign-identifier: campaign-identifier }
        (merge campaign-data {
          current-funding: (- (get current-funding campaign-data) withdrawal-amount),
          total-withdrawals: (+ (get total-withdrawals campaign-data) u1)
        })
      )
      
      (ok beneficiary-net-amount)
    )
  )
)

;; Request refund for failed or cancelled campaign
(define-public (request-contribution-refund (campaign-identifier uint))
  (let (
    (campaign-data (unwrap! (map-get? medical-campaigns { campaign-identifier: campaign-identifier }) 
                      ERR-CAMPAIGN-NOT-FOUND))
    (contribution-data (unwrap! (map-get? campaign-contributions 
                          { campaign-identifier: campaign-identifier, contributor: tx-sender })
                          ERR-NO-CONTRIBUTION-FOUND))
  )
    ;; Validate refund eligibility conditions
    (asserts! (verify-campaign-exists campaign-identifier) ERR-CAMPAIGN-NOT-FOUND)
    (asserts! (> (get contribution-amount contribution-data) u0) ERR-INVALID-AMOUNT)
    (asserts! (or (> block-height (get campaign-end-height campaign-data))
                  (is-eq (get campaign-status campaign-data) campaign-terminated)
                  (is-eq (get medical-verification-status campaign-data) medical-verification-rejected))
              ERR-REFUND-NOT-AVAILABLE)
    (asserts! (< (get current-funding campaign-data) (get funding-goal campaign-data))
              ERR-REFUND-NOT-AVAILABLE)
    
    ;; Process refund transaction
    (let (
      (total-refund-amount (get contribution-amount contribution-data))
    )
      ;; Return funds to contributor
      (try! (as-contract (stx-transfer? total-refund-amount tx-sender tx-sender)))
      
      ;; Remove contribution record from ledger
      (map-delete campaign-contributions { campaign-identifier: campaign-identifier, contributor: tx-sender })
      
      ;; Update campaign totals after refund
      (map-set medical-campaigns
        { campaign-identifier: campaign-identifier }
        (merge campaign-data {
          current-funding: (- (get current-funding campaign-data) total-refund-amount),
          total-contributors: (- (get total-contributors campaign-data) u1)
        })
      )
      
      (ok total-refund-amount)
    )
  )
)

;; Update medical verification status (administrator only)
(define-public (set-medical-verification (campaign-identifier uint) (verification-status uint))
  (let (
    (campaign-data (unwrap! (map-get? medical-campaigns { campaign-identifier: campaign-identifier }) 
                      ERR-CAMPAIGN-NOT-FOUND))
  )
    ;; Validate administrator authorization
    (asserts! (verify-campaign-exists campaign-identifier) ERR-CAMPAIGN-NOT-FOUND)
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (or (is-eq verification-status medical-verification-pending)
                  (is-eq verification-status medical-verification-approved)
                  (is-eq verification-status medical-verification-rejected))
              ERR-INVALID-VERIFICATION-STATUS)
    
    ;; Update verification status
    (map-set medical-campaigns
      { campaign-identifier: campaign-identifier }
      (merge campaign-data { medical-verification-status: verification-status })
    )
    
    (ok verification-status)
  )
)

;; Terminate active campaign (administrator or creator only)
(define-public (terminate-campaign (campaign-identifier uint))
  (let (
    (campaign-data (unwrap! (map-get? medical-campaigns { campaign-identifier: campaign-identifier }) 
                      ERR-CAMPAIGN-NOT-FOUND))
  )
    ;; Validate termination authorization
    (asserts! (verify-campaign-exists campaign-identifier) ERR-CAMPAIGN-NOT-FOUND)
    (asserts! (or (is-eq tx-sender contract-owner)
                  (is-eq tx-sender (get campaign-owner campaign-data)))
              ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get campaign-status campaign-data) campaign-active) ERR-CAMPAIGN-NOT-ACTIVE)
    
    ;; Set campaign status to terminated
    (map-set medical-campaigns
      { campaign-identifier: campaign-identifier }
      (merge campaign-data { campaign-status: campaign-terminated })
    )
    
    (ok campaign-identifier)
  )
)

;; Retrieve complete campaign details
(define-read-only (fetch-campaign-details (campaign-identifier uint))
  (if (verify-campaign-exists campaign-identifier)
    (map-get? medical-campaigns { campaign-identifier: campaign-identifier })
    none
  )
)

;; Retrieve contributor's donation record for specific campaign
(define-read-only (fetch-contribution-details (campaign-identifier uint) (contributor principal))
  (if (verify-campaign-exists campaign-identifier)
    (map-get? campaign-contributions { campaign-identifier: campaign-identifier, contributor: contributor })
    none
  )
)

;; Retrieve all campaigns created by specific user
(define-read-only (fetch-user-campaigns (campaign-creator principal))
  (map-get? user-created-campaigns { campaign-creator: campaign-creator })
)

;; Retrieve contributor's aggregate platform statistics
(define-read-only (fetch-contributor-statistics (contributor principal))
  (map-get? contributor-statistics { contributor: contributor })
)

;; Retrieve platform-wide aggregate statistics
(define-read-only (fetch-platform-statistics)
  {
    total-campaigns: (var-get platform-total-campaigns),
    total-raised: (var-get platform-total-raised),
    fee-basis-points: (var-get platform-fee-percentage),
    next-id: (var-get campaign-id-counter)
  }
)

;; Check if campaign is currently accepting contributions
(define-read-only (check-campaign-active (campaign-identifier uint))
  (if (verify-campaign-exists campaign-identifier)
    (match (map-get? medical-campaigns { campaign-identifier: campaign-identifier })
      campaign-data (and (is-eq (get campaign-status campaign-data) campaign-active)
                    (<= block-height (get campaign-end-height campaign-data))
                    (< (get current-funding campaign-data) (get funding-goal campaign-data)))
      false
    )
    false
  )
)

;; Calculate remaining blocks until campaign deadline
(define-read-only (calculate-remaining-blocks (campaign-identifier uint))
  (if (verify-campaign-exists campaign-identifier)
    (match (map-get? medical-campaigns { campaign-identifier: campaign-identifier })
      campaign-data (if (> (get campaign-end-height campaign-data) block-height)
                 (some (- (get campaign-end-height campaign-data) block-height))
                 (some u0))
      none
    )
    none
  )
)

;; Calculate funding progress as basis points (10000 equals 100%)
(define-read-only (calculate-funding-progress (campaign-identifier uint))
  (if (verify-campaign-exists campaign-identifier)
    (match (map-get? medical-campaigns { campaign-identifier: campaign-identifier })
      campaign-data (some (/ (* (get current-funding campaign-data) u10000) (get funding-goal campaign-data)))
      none
    )
    none
  )
)

;; Update platform fee percentage (administrator only)
(define-public (update-platform-fee (new-fee-basis-points uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= new-fee-basis-points u1000) ERR-INVALID-AMOUNT)
    (var-set platform-fee-percentage new-fee-basis-points)
    (ok new-fee-basis-points)
  )
)