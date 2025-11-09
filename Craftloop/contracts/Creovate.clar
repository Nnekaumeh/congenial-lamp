;; Decentralized Artisan Guild Smart Contract
;; A comprehensive blockchain-based system for managing collaborative crafting guilds
;; Enables artisans to pool resources, create and fund crafting ventures, track contributions,
;; distribute earnings based on skill investment ratios, and participate in democratic guild governance through motions and voting

;; Error handling constants with ERR prefix in kebab-case format
(define-constant ERR-UNAUTHORIZED-ACCESS (err u1))
(define-constant ERR-ARTISAN-NOT-FOUND (err u2))
(define-constant ERR-ARTISAN-ALREADY-EXISTS (err u3))
(define-constant ERR-INSUFFICIENT-FUNDS (err u4))
(define-constant ERR-INVALID-AMOUNT (err u5))
(define-constant ERR-VENTURE-NOT-FOUND (err u6))
(define-constant ERR-VENTURE-ALREADY-EXISTS (err u7))
(define-constant ERR-VENTURE-NOT-ACTIVE (err u8))
(define-constant ERR-INVALID-SHARE-PERCENTAGE (err u9))
(define-constant ERR-WITHDRAWAL-NOT-ALLOWED (err u10))
(define-constant ERR-VOTING-PERIOD-ENDED (err u11))
(define-constant ERR-ALREADY-VOTED (err u12))
(define-constant ERR-MINIMUM-ARTISANS-NOT-MET (err u13))
(define-constant ERR-INVALID-INPUT (err u14))
(define-constant ERR-INVALID-STRING-LENGTH (err u15))

;; System configuration constants in kebab-case
(define-constant guild-master-principal tx-sender)
(define-constant minimum-guild-artisans u3)
(define-constant maximum-individual-stake-percentage u40)
(define-constant deliberation-period-in-blocks u1008)
(define-constant maximum-venture-duration-in-blocks u52560)
(define-constant maximum-uint-value u340282366920938463463374607431768211455)

;; Data mapping for artisan profile information including skill points and engagement metrics
(define-map artisan-profiles
  principal
  {
    skill-points: uint,
    total-invested-amount: uint,
    apprenticeship-start-date: uint,
    artisan-active-status: bool
  }
)

;; Data mapping for crafting venture details including funding goals and performance metrics
(define-map crafting-ventures
  uint
  {
    venture-name: (string-ascii 50),
    venture-blueprint: (string-ascii 200),
    required-capital-amount: uint,
    collected-capital-amount: uint,
    projected-profit-amount: uint,
    venture-current-phase: (string-ascii 20),
    venture-initialization-date: uint,
    venture-completion-target-date: uint,
    venture-master-craftsman: principal
  }
)

;; Data mapping to track accumulated earnings and distribution history for each venture
(define-map venture-earnings-tracking
  uint
  {
    accumulated-total-earnings: uint,
    amount-already-disbursed: uint,
    most-recent-disbursement-date: uint
  }
)

;; Data mapping to record individual artisan investments in specific crafting ventures
(define-map artisan-venture-investments
  { venture-identifier: uint, investing-artisan: principal }
  {
    investment-amount: uint,
    investment-timestamp: uint
  }
)

;; Data mapping to manage guild motions and voting outcomes
(define-map guild-motions
  uint
  {
    motion-proposer: principal,
    motion-subject-title: (string-ascii 100),
    motion-detailed-rationale: (string-ascii 300),
    motion-category-type: (string-ascii 30),
    target-artisan-principal: (optional principal),
    motion-monetary-amount: (optional uint),
    accumulated-supporting-votes: uint,
    accumulated-opposing-votes: uint,
    motion-voting-deadline-block: uint,
    motion-execution-status: bool
  }
)

;; Data mapping to prevent duplicate voting and track artisan voting preferences
(define-map voting-ledger
  { motion-identifier: uint, voting-artisan: principal }
  { artisan-voted-flag: bool, artisan-vote-direction: (string-ascii 10) }
)

;; Global state variables tracking guild-wide metrics and counters
(define-data-var upcoming-venture-identifier uint u1)
(define-data-var upcoming-motion-identifier uint u1)
(define-data-var current-total-active-artisans uint u0)
(define-data-var current-total-skill-points uint u0)
(define-data-var guild-treasury-balance uint u0)

;; Helper function to validate string length constraints for venture and motion fields
(define-private (validate-string-within-length-bounds (input-string (string-ascii 300)) (minimum-length uint) (maximum-length uint))
  (let ((string-character-count (len input-string)))
    (and (>= string-character-count minimum-length) (<= string-character-count maximum-length))
  )
)

;; Helper function to validate venture name follows naming constraints
(define-private (is-venture-name-valid (venture-name-input (string-ascii 50)))
  (validate-string-within-length-bounds venture-name-input u1 u50)
)

;; Helper function to validate venture blueprint meets minimum and maximum requirements
(define-private (is-venture-blueprint-valid (venture-blueprint-input (string-ascii 200)))
  (validate-string-within-length-bounds venture-blueprint-input u1 u200)
)

;; Helper function to validate motion title formatting and length
(define-private (is-motion-title-valid (motion-title-input (string-ascii 100)))
  (validate-string-within-length-bounds motion-title-input u1 u100)
)

;; Helper function to validate motion rationale meets formatting requirements
(define-private (is-motion-rationale-valid (motion-rationale-input (string-ascii 300)))
  (validate-string-within-length-bounds motion-rationale-input u1 u300)
)

;; Helper function to ensure motion type is one of the allowed governance categories
(define-private (is-motion-type-supported (motion-type-value (string-ascii 30)))
  (or (is-eq motion-type-value "ADD_ARTISAN")
      (is-eq motion-type-value "REMOVE_ARTISAN")
      (is-eq motion-type-value "FUND_ALLOCATION")
      (is-eq motion-type-value "POLICY_CHANGE")
      (is-eq motion-type-value "OTHER"))
)

;; Helper function to validate that motion target field is present when required by motion type
(define-private (is-motion-target-valid (motion-type-input (string-ascii 30)) (optional-target (optional principal)))
  (if (or (is-eq motion-type-input "ADD_ARTISAN") (is-eq motion-type-input "REMOVE_ARTISAN"))
    (is-some optional-target)
    true
  )
)

;; Helper function to verify monetary amount is provided for fund allocation motions
(define-private (is-motion-monetary-amount-valid (motion-type-input (string-ascii 30)) (optional-amount (optional uint)))
  (if (is-eq motion-type-input "FUND_ALLOCATION")
    (match optional-amount
      amount-value (> amount-value u0)
      false
    )
    true
  )
)

;; Public function to enroll a new artisan in the guild with initial skill stake
;; Validates artisan uniqueness, stake percentage limits, and updates guild membership totals
(define-public (enroll-artisan-in-guild (new-artisan-principal principal) (initial-skill-points uint))
  (let (
    (artisan-already-exists (map-get? artisan-profiles new-artisan-principal))
    (existing-total-points (var-get current-total-skill-points))
    (updated-total-points (+ existing-total-points initial-skill-points))
    (new-artisan-stake-percentage (/ (* initial-skill-points u100) updated-total-points))
  )
    (asserts! (is-none artisan-already-exists) ERR-ARTISAN-ALREADY-EXISTS)
    (asserts! (<= new-artisan-stake-percentage maximum-individual-stake-percentage) ERR-INVALID-SHARE-PERCENTAGE)
    (asserts! (> initial-skill-points u0) ERR-INVALID-AMOUNT)
    
    (map-set artisan-profiles new-artisan-principal {
      skill-points: initial-skill-points,
      total-invested-amount: u0,
      apprenticeship-start-date: block-height,
      artisan-active-status: true
    })
    
    (var-set current-total-active-artisans (+ (var-get current-total-active-artisans) u1))
    (var-set current-total-skill-points updated-total-points)
    
    (ok true)
  )
)

;; Public function to deactivate artisan participation in the guild
;; Only callable by guild master, maintains minimum artisan threshold, and updates skill accounting
(define-public (deactivate-artisan-from-guild (artisan-to-deactivate principal))
  (let (
    (artisan-profile-data (unwrap! (map-get? artisan-profiles artisan-to-deactivate) ERR-ARTISAN-NOT-FOUND))
    (artisan-skill-points (get skill-points artisan-profile-data))
    (current-active-artisan-count (var-get current-total-active-artisans))
    (existing-total-points (var-get current-total-skill-points))
  )
    (asserts! (is-eq tx-sender guild-master-principal) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get artisan-active-status artisan-profile-data) ERR-ARTISAN-NOT-FOUND)
    (asserts! (> current-active-artisan-count minimum-guild-artisans) ERR-MINIMUM-ARTISANS-NOT-MET)
    (asserts! (>= existing-total-points artisan-skill-points) ERR-INVALID-AMOUNT)
    
    (map-set artisan-profiles artisan-to-deactivate 
      {
        skill-points: (get skill-points artisan-profile-data),
        total-invested-amount: (get total-invested-amount artisan-profile-data),
        apprenticeship-start-date: (get apprenticeship-start-date artisan-profile-data),
        artisan-active-status: false
      }
    )
    
    (var-set current-total-active-artisans (- current-active-artisan-count u1))
    (var-set current-total-skill-points (- existing-total-points artisan-skill-points))
    
    (ok true)
  )
)

;; Public function to initiate a new crafting venture with specified investment targets
;; Validates artisan authorization, parameter constraints, and initializes venture earnings tracking
(define-public (initiate-new-crafting-venture 
  (venture-name-input (string-ascii 50))
  (venture-blueprint-input (string-ascii 200))
  (capital-target-amount uint)
  (projected-profit-amount-input uint)
  (venture-duration-in-blocks uint)
)
  (let (
    (venture-id-assignment (var-get upcoming-venture-identifier))
    (caller-artisan-profile (unwrap! (map-get? artisan-profiles tx-sender) ERR-ARTISAN-NOT-FOUND))
    (venture-completion-timestamp (+ block-height venture-duration-in-blocks))
  )
    (asserts! (get artisan-active-status caller-artisan-profile) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-venture-name-valid venture-name-input) ERR-INVALID-STRING-LENGTH)
    (asserts! (is-venture-blueprint-valid venture-blueprint-input) ERR-INVALID-STRING-LENGTH)
    (asserts! (> capital-target-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= projected-profit-amount-input u0) ERR-INVALID-AMOUNT)
    (asserts! (and (> venture-duration-in-blocks u0) (<= venture-duration-in-blocks maximum-venture-duration-in-blocks)) ERR-INVALID-INPUT)
    (asserts! (<= venture-duration-in-blocks (- maximum-uint-value block-height)) ERR-INVALID-INPUT)
    
    (map-set crafting-ventures venture-id-assignment {
      venture-name: venture-name-input,
      venture-blueprint: venture-blueprint-input,
      required-capital-amount: capital-target-amount,
      collected-capital-amount: u0,
      projected-profit-amount: projected-profit-amount-input,
      venture-current-phase: "FUNDING",
      venture-initialization-date: block-height,
      venture-completion-target-date: venture-completion-timestamp,
      venture-master-craftsman: tx-sender
    })
    
    (map-set venture-earnings-tracking venture-id-assignment {
      accumulated-total-earnings: u0,
      amount-already-disbursed: u0,
      most-recent-disbursement-date: u0
    })
    
    (var-set upcoming-venture-identifier (+ venture-id-assignment u1))
    
    (ok venture-id-assignment)
  )
)

;; Public function to allow artisans to contribute funds toward venture investment goals
;; Records individual contributions, updates venture funding status, and manages guild treasury
(define-public (contribute-funds-to-crafting-venture (venture-id-input uint) (contribution-amount uint))
  (let (
    (venture-data (unwrap! (map-get? crafting-ventures venture-id-input) ERR-VENTURE-NOT-FOUND))
    (contributor-artisan-profile (unwrap! (map-get? artisan-profiles tx-sender) ERR-ARTISAN-NOT-FOUND))
    (current-collected-amount (get collected-capital-amount venture-data))
    (target-capital-requirement (get required-capital-amount venture-data))
    (updated-collected-amount (+ current-collected-amount contribution-amount))
    (current-treasury-balance (var-get guild-treasury-balance))
    (artisan-current-total-investment (get total-invested-amount contributor-artisan-profile))
  )
    (asserts! (get artisan-active-status contributor-artisan-profile) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get venture-current-phase venture-data) "FUNDING") ERR-VENTURE-NOT-ACTIVE)
    (asserts! (> contribution-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= updated-collected-amount target-capital-requirement) ERR-INVALID-AMOUNT)
    (asserts! (<= contribution-amount (- maximum-uint-value current-treasury-balance)) ERR-INVALID-AMOUNT)
    (asserts! (<= contribution-amount (- maximum-uint-value artisan-current-total-investment)) ERR-INVALID-AMOUNT)
    
    (map-set artisan-venture-investments 
      { venture-identifier: venture-id-input, investing-artisan: tx-sender }
      {
        investment-amount: contribution-amount,
        investment-timestamp: block-height
      }
    )
    
    (map-set crafting-ventures venture-id-input 
      {
        venture-name: (get venture-name venture-data),
        venture-blueprint: (get venture-blueprint venture-data),
        required-capital-amount: (get required-capital-amount venture-data),
        collected-capital-amount: updated-collected-amount,
        projected-profit-amount: (get projected-profit-amount venture-data),
        venture-current-phase: (if (is-eq updated-collected-amount target-capital-requirement) "ACTIVE" "FUNDING"),
        venture-initialization-date: (get venture-initialization-date venture-data),
        venture-completion-target-date: (get venture-completion-target-date venture-data),
        venture-master-craftsman: (get venture-master-craftsman venture-data)
      }
    )
    
    (map-set artisan-profiles tx-sender 
      {
        skill-points: (get skill-points contributor-artisan-profile),
        total-invested-amount: (+ artisan-current-total-investment contribution-amount),
        apprenticeship-start-date: (get apprenticeship-start-date contributor-artisan-profile),
        artisan-active-status: (get artisan-active-status contributor-artisan-profile)
      }
    )
    
    (var-set guild-treasury-balance (+ current-treasury-balance contribution-amount))
    
    (ok true)
  )
)

;; Public function for venture managers to report earnings from crafting operations
;; Updates earnings accumulation and adds funds to guild treasury
(define-public (record-crafting-venture-earnings (venture-id-input uint) (earnings-amount-received uint))
  (let (
    (venture-data (unwrap! (map-get? crafting-ventures venture-id-input) ERR-VENTURE-NOT-FOUND))
    (earnings-tracking-data (unwrap! (map-get? venture-earnings-tracking venture-id-input) ERR-VENTURE-NOT-FOUND))
    (current-treasury-balance (var-get guild-treasury-balance))
    (existing-accumulated-earnings (get accumulated-total-earnings earnings-tracking-data))
  )
    (asserts! (is-eq tx-sender (get venture-master-craftsman venture-data)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get venture-current-phase venture-data) "ACTIVE") ERR-VENTURE-NOT-ACTIVE)
    (asserts! (> earnings-amount-received u0) ERR-INVALID-AMOUNT)
    (asserts! (<= earnings-amount-received (- maximum-uint-value current-treasury-balance)) ERR-INVALID-AMOUNT)
    (asserts! (<= earnings-amount-received (- maximum-uint-value existing-accumulated-earnings)) ERR-INVALID-AMOUNT)
    
    (map-set venture-earnings-tracking venture-id-input 
      {
        accumulated-total-earnings: (+ existing-accumulated-earnings earnings-amount-received),
        amount-already-disbursed: (get amount-already-disbursed earnings-tracking-data),
        most-recent-disbursement-date: (get most-recent-disbursement-date earnings-tracking-data)
      }
    )
    
    (var-set guild-treasury-balance (+ current-treasury-balance earnings-amount-received))
    
    (ok true)
  )
)

;; Public function to enable venture managers to distribute accumulated profits to venture contributors
;; Calculates available proceeds and marks distribution as completed
(define-public (execute-venture-profit-distribution (venture-id-input uint))
  (let (
    (venture-data (unwrap! (map-get? crafting-ventures venture-id-input) ERR-VENTURE-NOT-FOUND))
    (earnings-tracking-data (unwrap! (map-get? venture-earnings-tracking venture-id-input) ERR-VENTURE-NOT-FOUND))
    (total-accumulated-venture-earnings (get accumulated-total-earnings earnings-tracking-data))
    (prior-disbursement-amount (get amount-already-disbursed earnings-tracking-data))
    (distributable-profit-proceeds (- total-accumulated-venture-earnings prior-disbursement-amount))
  )
    (asserts! (is-eq tx-sender (get venture-master-craftsman venture-data)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> distributable-profit-proceeds u0) ERR-INSUFFICIENT-FUNDS)
    
    (map-set venture-earnings-tracking venture-id-input 
      {
        accumulated-total-earnings: (get accumulated-total-earnings earnings-tracking-data),
        amount-already-disbursed: total-accumulated-venture-earnings,
        most-recent-disbursement-date: block-height
      }
    )
    
    (ok distributable-profit-proceeds)
  )
)

;; Read-only function to compute artisan's proportional profit entitlement from a venture
;; Returns percentage share based on investment contribution ratio
(define-read-only (compute-artisan-profit-entitlement-percentage (venture-id-input uint) (artisan-principal-input principal))
  (let (
    (venture-data (map-get? crafting-ventures venture-id-input))
    (artisan-investment-data (map-get? artisan-venture-investments { venture-identifier: venture-id-input, investing-artisan: artisan-principal-input }))
  )
    (match venture-data
      venture-info (match artisan-investment-data
        investment-info (let (
          (artisan-investment-amount (get investment-amount investment-info))
          (total-venture-capital (get collected-capital-amount venture-info))
        )
          (if (> total-venture-capital u0)
            (some (/ (* artisan-investment-amount u100) total-venture-capital))
            none
          )
        )
        none
      )
      none
    )
  )
)

;; Public function to create guild motions for guild decision-making
;; Validates motion parameters and initializes voting period
(define-public (create-guild-motion 
  (motion-title-input (string-ascii 100))
  (motion-rationale-input (string-ascii 300))
  (motion-type-input (string-ascii 30))
  (optional-target-artisan (optional principal))
  (optional-monetary-amount (optional uint))
)
  (let (
    (motion-id-assignment (var-get upcoming-motion-identifier))
    (motion-proposer-artisan-profile (unwrap! (map-get? artisan-profiles tx-sender) ERR-ARTISAN-NOT-FOUND))
    (voting-deadline-block-number (+ block-height deliberation-period-in-blocks))
  )
    (asserts! (get artisan-active-status motion-proposer-artisan-profile) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-motion-title-valid motion-title-input) ERR-INVALID-STRING-LENGTH)
    (asserts! (is-motion-rationale-valid motion-rationale-input) ERR-INVALID-STRING-LENGTH)
    (asserts! (is-motion-type-supported motion-type-input) ERR-INVALID-INPUT)
    (asserts! (is-motion-target-valid motion-type-input optional-target-artisan) ERR-INVALID-INPUT)
    (asserts! (is-motion-monetary-amount-valid motion-type-input optional-monetary-amount) ERR-INVALID-AMOUNT)
    (asserts! (<= deliberation-period-in-blocks (- maximum-uint-value block-height)) ERR-INVALID-INPUT)
    
    (map-set guild-motions motion-id-assignment {
      motion-proposer: tx-sender,
      motion-subject-title: motion-title-input,
      motion-detailed-rationale: motion-rationale-input,
      motion-category-type: motion-type-input,
      target-artisan-principal: optional-target-artisan,
      motion-monetary-amount: optional-monetary-amount,
      accumulated-supporting-votes: u0,
      accumulated-opposing-votes: u0,
      motion-voting-deadline-block: voting-deadline-block-number,
      motion-execution-status: false
    })
    
    (var-set upcoming-motion-identifier (+ motion-id-assignment u1))
    
    (ok motion-id-assignment)
  )
)

;; Public function to allow artisans to cast weighted votes on guild motions
;; Prevents double voting, validates voting period, and accumulates skill-weighted vote totals
(define-public (cast-artisan-vote-on-motion (motion-id-input uint) (artisan-voting-affirmatively bool))
  (let (
    (motion-data (unwrap! (map-get? guild-motions motion-id-input) ERR-VENTURE-NOT-FOUND))
    (voting-artisan-profile (unwrap! (map-get? artisan-profiles tx-sender) ERR-ARTISAN-NOT-FOUND))
    (prior-vote-record (map-get? voting-ledger { motion-identifier: motion-id-input, voting-artisan: tx-sender }))
    (artisan-voting-power-points (get skill-points voting-artisan-profile))
    (current-supporting-vote-total (get accumulated-supporting-votes motion-data))
    (current-opposing-vote-total (get accumulated-opposing-votes motion-data))
  )
    (asserts! (get artisan-active-status voting-artisan-profile) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (< block-height (get motion-voting-deadline-block motion-data)) ERR-VOTING-PERIOD-ENDED)
    (asserts! (is-none prior-vote-record) ERR-ALREADY-VOTED)
    (asserts! (> artisan-voting-power-points u0) ERR-INVALID-AMOUNT)
    
    (if artisan-voting-affirmatively
      (asserts! (<= artisan-voting-power-points (- maximum-uint-value current-supporting-vote-total)) ERR-INVALID-AMOUNT)
      (asserts! (<= artisan-voting-power-points (- maximum-uint-value current-opposing-vote-total)) ERR-INVALID-AMOUNT)
    )
    
    (map-set voting-ledger 
      { motion-identifier: motion-id-input, voting-artisan: tx-sender }
      { artisan-voted-flag: true, artisan-vote-direction: (if artisan-voting-affirmatively "FOR" "AGAINST") }
    )
    
    (map-set guild-motions motion-id-input 
      {
        motion-proposer: (get motion-proposer motion-data),
        motion-subject-title: (get motion-subject-title motion-data),
        motion-detailed-rationale: (get motion-detailed-rationale motion-data),
        motion-category-type: (get motion-category-type motion-data),
        target-artisan-principal: (get target-artisan-principal motion-data),
        motion-monetary-amount: (get motion-monetary-amount motion-data),
        accumulated-supporting-votes: (if artisan-voting-affirmatively 
          (+ current-supporting-vote-total artisan-voting-power-points)
          current-supporting-vote-total
        ),
        accumulated-opposing-votes: (if artisan-voting-affirmatively 
          current-opposing-vote-total
          (+ current-opposing-vote-total artisan-voting-power-points)
        ),
        motion-voting-deadline-block: (get motion-voting-deadline-block motion-data),
        motion-execution-status: (get motion-execution-status motion-data)
      }
    )
    
    (ok true)
  )
)

;; Read-only function to retrieve stored artisan profile information and activity status
(define-read-only (query-artisan-profile-details (artisan-principal-input principal))
  (map-get? artisan-profiles artisan-principal-input)
)

;; Read-only function to retrieve complete crafting venture information and status
(define-read-only (query-crafting-venture-details (venture-id-input uint))
  (map-get? crafting-ventures venture-id-input)
)

;; Read-only function to retrieve earnings tracking and distribution history for ventures
(define-read-only (query-venture-earnings-tracking-details (venture-id-input uint))
  (map-get? venture-earnings-tracking venture-id-input)
)

;; Read-only function to retrieve specific artisan investment records for a venture
(define-read-only (query-artisan-investment-in-venture (venture-id-input uint) (artisan-principal-input principal))
  (map-get? artisan-venture-investments { venture-identifier: venture-id-input, investing-artisan: artisan-principal-input })
)

;; Read-only function to retrieve complete guild motion information and voting results
(define-read-only (query-guild-motion-details (motion-id-input uint))
  (map-get? guild-motions motion-id-input)
)

;; Read-only function to retrieve aggregate guild statistics and performance metrics
(define-read-only (query-guild-system-statistics)
  {
    total-active-artisans: (var-get current-total-active-artisans),
    total-outstanding-skill-points: (var-get current-total-skill-points),
    current-treasury-reserve-balance: (var-get guild-treasury-balance),
    next-pending-venture-identifier: (var-get upcoming-venture-identifier),
    next-pending-motion-identifier: (var-get upcoming-motion-identifier)
  }
)

;; Read-only function to verify whether an artisan possesses active voting rights
(define-read-only (check-artisan-has-active-voting-rights (artisan-principal-input principal))
  (match (map-get? artisan-profiles artisan-principal-input)
    artisan-profile-data (get artisan-active-status artisan-profile-data)
    false
  )
)

;; Read-only function to calculate total number of votes cast for and against a motion
(define-read-only (query-motion-total-voting-participation (motion-id-input uint))
  (match (map-get? guild-motions motion-id-input)
    motion-data (+ (get accumulated-supporting-votes motion-data) (get accumulated-opposing-votes motion-data))
    u0
  )
)