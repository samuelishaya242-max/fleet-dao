;; Fleet Insurance DAO - Collective Vehicle Coverage Pool
;; A decentralized insurance pool for vehicle owners

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-MEMBER (err u101))
(define-constant ERR-NOT-MEMBER (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-INSUFFICIENT-BALANCE (err u104))
(define-constant ERR-CLAIM-NOT-FOUND (err u105))
(define-constant ERR-CLAIM-NOT-PENDING (err u106))
(define-constant ERR-ALREADY-VOTED (err u107))
(define-constant ERR-VOTING-CLOSED (err u108))
(define-constant ERR-CLAIM-NOT-APPROVED (err u109))
(define-constant ERR-CLAIM-ALREADY-PAID (err u110))
(define-constant ERR-PREMIUM-NOT-PAID (err u111))
(define-constant ERR-INVALID-VEHICLE-TYPE (err u112))
(define-constant ERR-INVALID-COVERAGE (err u113))
(define-constant ERR-VEHICLE-NOT-FOUND (err u114))
(define-constant ERR-CLAIM-TOO-HIGH (err u115))

;; Vehicle type constants
(define-constant VEHICLE-TYPE-SEDAN u1)
(define-constant VEHICLE-TYPE-SUV u2)
(define-constant VEHICLE-TYPE-TRUCK u3)
(define-constant VEHICLE-TYPE-VAN u4)
(define-constant VEHICLE-TYPE-MOTORCYCLE u5)

;; Coverage level constants
(define-constant COVERAGE-BASIC u1)
(define-constant COVERAGE-STANDARD u2)
(define-constant COVERAGE-PREMIUM u3)

;; Claim status constants
(define-constant CLAIM-STATUS-PENDING u1)
(define-constant CLAIM-STATUS-APPROVED u2)
(define-constant CLAIM-STATUS-REJECTED u3)
(define-constant CLAIM-STATUS-PAID u4)

;; Voting period in blocks (approximately 7 days)
(define-constant VOTING-PERIOD u10080)

;; Base premium rate (in micro-STX per month)
(define-constant BASE-PREMIUM-RATE u5000000)

;; Minimum approval percentage (60%)
(define-constant MIN-APPROVAL-PERCENTAGE u60)

;; Data Variables
(define-data-var claim-nonce uint u0)
(define-data-var total-pool-balance uint u0)
(define-data-var total-members uint u0)
(define-data-var total-claims-filed uint u0)
(define-data-var total-claims-paid uint u0)
(define-data-var base-premium-multiplier uint u100) ;; percentage

;; Data Maps

;; Member information
(define-map members
  principal
  {
    registered-at: uint,
    last-premium-paid: uint,
    total-premiums-paid: uint,
    claims-filed: uint,
    claims-approved: uint,
    risk-score: uint,
    is-active: bool,
    votes-cast: uint
  }
)

;; Vehicle information
(define-map vehicles
  { owner: principal }
  {
    vehicle-id: (string-ascii 50),
    vehicle-type: uint,
    valuation: uint,
    coverage-level: uint,
    registered-at: uint
  }
)

;; Claims information
(define-map claims
  uint
  {
    claimant: principal,
    amount: uint,
    description: (string-utf8 500),
    filed-at: uint,
    status: uint,
    votes-for: uint,
    votes-against: uint,
    total-voters: uint,
    voting-deadline: uint,
    paid-at: uint
  }
)

;; Voting records
(define-map claim-votes
  { claim-id: uint, voter: principal }
  { voted: bool, vote-value: bool }
)

;; Premium payment tracking
(define-map premium-payments
  { member: principal, period: uint }
  { amount: uint, paid-at: uint }
)

;; Private Functions

(define-private (is-valid-vehicle-type (vehicle-type uint))
  (or
    (is-eq vehicle-type VEHICLE-TYPE-SEDAN)
    (is-eq vehicle-type VEHICLE-TYPE-SUV)
    (is-eq vehicle-type VEHICLE-TYPE-TRUCK)
    (is-eq vehicle-type VEHICLE-TYPE-VAN)
    (is-eq vehicle-type VEHICLE-TYPE-MOTORCYCLE)
  )
)

(define-private (is-valid-coverage-level (coverage uint))
  (or
    (is-eq coverage COVERAGE-BASIC)
    (is-eq coverage COVERAGE-STANDARD)
    (is-eq coverage COVERAGE-PREMIUM)
  )
)

(define-private (get-vehicle-type-multiplier (vehicle-type uint))
  (if (is-eq vehicle-type VEHICLE-TYPE-SEDAN)
    u100
    (if (is-eq vehicle-type VEHICLE-TYPE-SUV)
      u120
      (if (is-eq vehicle-type VEHICLE-TYPE-TRUCK)
        u150
        (if (is-eq vehicle-type VEHICLE-TYPE-VAN)
          u130
          u80  ;; Motorcycle
        )
      )
    )
  )
)

(define-private (get-coverage-multiplier (coverage uint))
  (if (is-eq coverage COVERAGE-BASIC)
    u100
    (if (is-eq coverage COVERAGE-STANDARD)
      u150
      u200  ;; Premium
    )
  )
)

(define-private (calculate-premium-internal (vehicle-type uint) (coverage uint) (valuation uint))
  (let
    (
      (vehicle-multiplier (get-vehicle-type-multiplier vehicle-type))
      (coverage-multiplier (get-coverage-multiplier coverage))
      (base-rate BASE-PREMIUM-RATE)
      (premium-mult (var-get base-premium-multiplier))
    )
    (/ (* (* (* base-rate vehicle-multiplier) coverage-multiplier) premium-mult) u1000000)
  )
)

(define-private (get-current-period (current-block uint))
  (/ current-block u4320) ;; Approximately 30 days in blocks
)

(define-private (is-premium-current (member principal) (current-block uint))
  (let
    (
      (member-data (unwrap! (map-get? members member) false))
      (current-period (get-current-period current-block))
      (last-payment-period (/ (get last-premium-paid member-data) u4320))
    )
    (>= last-payment-period (- current-period u1))
  )
)

(define-private (update-member-risk-score (member principal) (claim-approved bool))
  (let
    (
      (member-data (unwrap! (map-get? members member) false))
      (current-score (get risk-score member-data))
      (new-score (if claim-approved
        (+ current-score u10)
        (if (> current-score u5) (- current-score u5) u0)
      ))
    )
    (map-set members member (merge member-data { risk-score: new-score }))
    true
  )
)

;; Public Functions

(define-public (register-member (vehicle-id (string-ascii 50)) (vehicle-type uint) (valuation uint) (coverage-level uint))
  (let
    (
      (caller tx-sender)
    )
    ;; Check if already a member
    (asserts! (is-none (map-get? members caller)) ERR-ALREADY-MEMBER)
    ;; Validate vehicle type
    (asserts! (is-valid-vehicle-type vehicle-type) ERR-INVALID-VEHICLE-TYPE)
    ;; Validate coverage level
    (asserts! (is-valid-coverage-level coverage-level) ERR-INVALID-COVERAGE)
    ;; Validate valuation
    (asserts! (> valuation u0) ERR-INVALID-AMOUNT)
    
    ;; Register member
    (map-set members caller {
      registered-at: stacks-block-height,
      last-premium-paid: u0,
      total-premiums-paid: u0,
      claims-filed: u0,
      claims-approved: u0,
      risk-score: u50,
      is-active: true,
      votes-cast: u0
    })
    
    ;; Register vehicle
    (map-set vehicles { owner: caller } {
      vehicle-id: vehicle-id,
      vehicle-type: vehicle-type,
      valuation: valuation,
      coverage-level: coverage-level,
      registered-at: stacks-block-height
    })
    
    ;; Update total members
    (var-set total-members (+ (var-get total-members) u1))
    
    (ok true)
  )
)

(define-public (pay-premium (amount uint))
  (let
    (
      (caller tx-sender)
      (member-data (unwrap! (map-get? members caller) ERR-NOT-MEMBER))
      (vehicle-data (unwrap! (map-get? vehicles { owner: caller }) ERR-VEHICLE-NOT-FOUND))
      (required-premium (calculate-premium-internal 
        (get vehicle-type vehicle-data)
        (get coverage-level vehicle-data)
        (get valuation vehicle-data)
      ))
      (current-period (get-current-period stacks-block-height))
    )
    ;; Validate amount
    (asserts! (>= amount required-premium) ERR-INVALID-AMOUNT)
    
    ;; Transfer premium to contract
    (try! (stx-transfer? amount caller (as-contract tx-sender)))
    
    ;; Update member data
    (map-set members caller (merge member-data {
      last-premium-paid: stacks-block-height,
      total-premiums-paid: (+ (get total-premiums-paid member-data) amount)
    }))
    
    ;; Record payment
    (map-set premium-payments { member: caller, period: current-period } {
      amount: amount,
      paid-at: stacks-block-height
    })
    
    ;; Update pool balance
    (var-set total-pool-balance (+ (var-get total-pool-balance) amount))
    
    (ok true)
  )
)

(define-public (file-claim (amount uint) (description (string-utf8 500)))
  (let
    (
      (caller tx-sender)
      (member-data (unwrap! (map-get? members caller) ERR-NOT-MEMBER))
      (vehicle-data (unwrap! (map-get? vehicles { owner: caller }) ERR-VEHICLE-NOT-FOUND))
      (claim-id (+ (var-get claim-nonce) u1))
      (max-coverage (/ (* (get valuation vehicle-data) 
        (get-coverage-multiplier (get coverage-level vehicle-data))) u100))
    )
    ;; Check if member has paid premium
    (asserts! (is-premium-current caller stacks-block-height) ERR-PREMIUM-NOT-PAID)
    ;; Validate claim amount
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= amount max-coverage) ERR-CLAIM-TOO-HIGH)
    (asserts! (<= amount (var-get total-pool-balance)) ERR-INSUFFICIENT-BALANCE)
    
    ;; Create claim
    (map-set claims claim-id {
      claimant: caller,
      amount: amount,
      description: description,
      filed-at: stacks-block-height,
      status: CLAIM-STATUS-PENDING,
      votes-for: u0,
      votes-against: u0,
      total-voters: u0,
      voting-deadline: (+ stacks-block-height VOTING-PERIOD),
      paid-at: u0
    })
    
    ;; Update member claims count
    (map-set members caller (merge member-data {
      claims-filed: (+ (get claims-filed member-data) u1)
    }))
    
    ;; Update claim nonce and total claims
    (var-set claim-nonce claim-id)
    (var-set total-claims-filed (+ (var-get total-claims-filed) u1))
    
    (ok claim-id)
  )
)

(define-public (vote-on-claim (claim-id uint) (approve bool))
  (let
    (
      (caller tx-sender)
      (member-data (unwrap! (map-get? members caller) ERR-NOT-MEMBER))
      (claim-data (unwrap! (map-get? claims claim-id) ERR-CLAIM-NOT-FOUND))
      (vote-key { claim-id: claim-id, voter: caller })
    )
    ;; Check if member has paid premium
    (asserts! (is-premium-current caller stacks-block-height) ERR-PREMIUM-NOT-PAID)
    ;; Check if claim is pending
    (asserts! (is-eq (get status claim-data) CLAIM-STATUS-PENDING) ERR-CLAIM-NOT-PENDING)
    ;; Check if voting is still open
    (asserts! (< stacks-block-height (get voting-deadline claim-data)) ERR-VOTING-CLOSED)
    ;; Check if already voted
    (asserts! (is-none (map-get? claim-votes vote-key)) ERR-ALREADY-VOTED)
    ;; Prevent self-voting
    (asserts! (not (is-eq caller (get claimant claim-data))) ERR-NOT-AUTHORIZED)
    
    ;; Record vote
    (map-set claim-votes vote-key { voted: true, vote-value: approve })
    
    ;; Update claim votes
    (map-set claims claim-id (merge claim-data {
      votes-for: (if approve (+ (get votes-for claim-data) u1) (get votes-for claim-data)),
      votes-against: (if approve (get votes-against claim-data) (+ (get votes-against claim-data) u1)),
      total-voters: (+ (get total-voters claim-data) u1)
    }))
    
    ;; Update member votes cast
    (map-set members caller (merge member-data {
      votes-cast: (+ (get votes-cast member-data) u1)
    }))
    
    (ok true)
  )
)

(define-public (process-claim-result (claim-id uint))
  (let
    (
      (claim-data (unwrap! (map-get? claims claim-id) ERR-CLAIM-NOT-FOUND))
      (total-votes (get total-voters claim-data))
      (votes-for (get votes-for claim-data))
      (votes-against (get votes-against claim-data))
      (approval-percentage (if (> total-votes u0) (/ (* votes-for u100) total-votes) u0))
      (is-approved (>= approval-percentage MIN-APPROVAL-PERCENTAGE))
      (claimant (get claimant claim-data))
      (member-data (unwrap! (map-get? members claimant) ERR-NOT-MEMBER))
    )
    ;; Check if claim is pending
    (asserts! (is-eq (get status claim-data) CLAIM-STATUS-PENDING) ERR-CLAIM-NOT-PENDING)
    ;; Check if voting period ended
    (asserts! (>= stacks-block-height (get voting-deadline claim-data)) ERR-VOTING-CLOSED)
    
    ;; Update claim status
    (map-set claims claim-id (merge claim-data {
      status: (if is-approved CLAIM-STATUS-APPROVED CLAIM-STATUS-REJECTED)
    }))
    
    ;; Update member data if approved
    (if is-approved
      (map-set members claimant (merge member-data {
        claims-approved: (+ (get claims-approved member-data) u1)
      }))
      true
    )
    
    ;; Update risk score
    (update-member-risk-score claimant is-approved)
    
    (ok is-approved)
  )
)

(define-public (withdraw-claim (claim-id uint))
  (let
    (
      (caller tx-sender)
      (claim-data (unwrap! (map-get? claims claim-id) ERR-CLAIM-NOT-FOUND))
      (claim-amount (get amount claim-data))
    )
    ;; Check if caller is claimant
    (asserts! (is-eq caller (get claimant claim-data)) ERR-NOT-AUTHORIZED)
    ;; Check if claim is approved
    (asserts! (is-eq (get status claim-data) CLAIM-STATUS-APPROVED) ERR-CLAIM-NOT-APPROVED)
    ;; Check if not already paid
    (asserts! (is-eq (get paid-at claim-data) u0) ERR-CLAIM-ALREADY-PAID)
    ;; Check pool balance
    (asserts! (>= (var-get total-pool-balance) claim-amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Transfer claim amount
    (try! (as-contract (stx-transfer? claim-amount tx-sender caller)))
    
    ;; Update claim status
    (map-set claims claim-id (merge claim-data {
      status: CLAIM-STATUS-PAID,
      paid-at: stacks-block-height
    }))
    
    ;; Update pool balance
    (var-set total-pool-balance (- (var-get total-pool-balance) claim-amount))
    (var-set total-claims-paid (+ (var-get total-claims-paid) u1))
    
    (ok true)
  )
)

(define-public (update-vehicle-info (vehicle-type uint) (valuation uint) (coverage-level uint))
  (let
    (
      (caller tx-sender)
      (vehicle-data (unwrap! (map-get? vehicles { owner: caller }) ERR-VEHICLE-NOT-FOUND))
    )
    ;; Check if member
    (asserts! (is-some (map-get? members caller)) ERR-NOT-MEMBER)
    ;; Validate inputs
    (asserts! (is-valid-vehicle-type vehicle-type) ERR-INVALID-VEHICLE-TYPE)
    (asserts! (is-valid-coverage-level coverage-level) ERR-INVALID-COVERAGE)
    (asserts! (> valuation u0) ERR-INVALID-AMOUNT)
    
    ;; Update vehicle
    (map-set vehicles { owner: caller } (merge vehicle-data {
      vehicle-type: vehicle-type,
      valuation: valuation,
      coverage-level: coverage-level
    }))
    
    (ok true)
  )
)

;; Admin Functions

(define-public (set-premium-multiplier (new-multiplier uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> new-multiplier u0) ERR-INVALID-AMOUNT)
    (var-set base-premium-multiplier new-multiplier)
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-member-info (member principal))
  (map-get? members member)
)

(define-read-only (get-vehicle-info (owner principal))
  (map-get? vehicles { owner: owner })
)

(define-read-only (get-claim-details (claim-id uint))
  (map-get? claims claim-id)
)

(define-read-only (get-pool-balance)
  (ok (var-get total-pool-balance))
)

(define-read-only (get-total-members)
  (ok (var-get total-members))
)

(define-read-only (get-total-claims-filed)
  (ok (var-get total-claims-filed))
)

(define-read-only (get-total-claims-paid)
  (ok (var-get total-claims-paid))
)

(define-read-only (has-voted (claim-id uint) (voter principal))
  (is-some (map-get? claim-votes { claim-id: claim-id, voter: voter }))
)

(define-read-only (calculate-premium (vehicle-type uint) (coverage uint) (valuation uint))
  (ok (calculate-premium-internal vehicle-type coverage valuation))
)

(define-read-only (get-member-voting-power (member principal))
  (ok (is-premium-current member stacks-block-height))
)

(define-read-only (get-claim-vote-status (claim-id uint))
  (let
    (
      (claim-data (unwrap! (map-get? claims claim-id) ERR-CLAIM-NOT-FOUND))
      (total-votes (get total-voters claim-data))
      (votes-for (get votes-for claim-data))
    )
    (ok {
      votes-for: votes-for,
      votes-against: (get votes-against claim-data),
      total-voters: total-votes,
      approval-percentage: (if (> total-votes u0) (/ (* votes-for u100) total-votes) u0),
      voting-deadline: (get voting-deadline claim-data),
      is-voting-open: (< stacks-block-height (get voting-deadline claim-data))
    })
  )
)

(define-read-only (get-premium-payment-info (member principal) (period uint))
  (map-get? premium-payments { member: member, period: period })
)

(define-read-only (get-contract-stats)
  (ok {
    total-members: (var-get total-members),
    total-pool-balance: (var-get total-pool-balance),
    total-claims-filed: (var-get total-claims-filed),
    total-claims-paid: (var-get total-claims-paid),
    base-premium-multiplier: (var-get base-premium-multiplier)
  })
)

