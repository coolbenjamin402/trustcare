;; TrustCare - Telehealth Reputation System
;; A decentralized reputation and verification system for remote healthcare providers

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-rating (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-already-reviewed (err u105))
(define-constant err-unauthorized (err u106))

(define-constant min-rating u1)
(define-constant max-rating u10)
(define-constant initial-reputation u500)
(define-constant min-review-length u10)
(define-constant max-review-length u1000)

;; Data Variables
(define-data-var total-providers uint u0)
(define-data-var total-reviews uint u0)
(define-data-var total-consultations uint u0)

;; Data Maps

;; Provider profile storage
(define-map providers
  principal
  {
    name: (string-ascii 100),
    specialty: (string-ascii 100),
    credentials: (string-ascii 200),
    registration-block: uint,
    verified: bool,
    active: bool,
    total-consultations: uint,
    verification-date: (optional uint)
  }
)

;; Review storage - keyed by reviewer and provider
(define-map reviews
  { reviewer: principal, provider: principal }
  {
    rating: uint,
    review-text: (string-utf8 1000),
    timestamp: uint,
    consultation-verified: bool,
    helpful-count: uint,
    flagged: bool,
    flag-reason: (optional (string-utf8 200))
  }
)

;; Consultation records
(define-map consultations
  { patient: principal, provider: principal, consultation-id: uint }
  {
    date: uint,
    completed: bool,
    reviewed: bool,
    consultation-type: (string-ascii 50),
    notes: (optional (string-utf8 500))
  }
)

;; Track which users have reviewed which providers
(define-map user-reviews
  { user: principal, provider: principal }
  bool
)

;; Provider statistics
(define-map provider-stats
  principal
  {
    total-reviews: uint,
    average-rating: uint,
    five-star-count: uint,
    one-star-count: uint,
    last-review-block: uint,
    reputation-score: uint
  }
)

;; Helpful vote tracking
(define-map review-helpful-votes
  { voter: principal, reviewer: principal, provider: principal }
  bool
)

;; Provider review counter for consultation IDs
(define-map provider-consultation-counter
  principal
  uint
)

;; Private Functions

;; Calculate weighted reputation score
(define-private (calculate-weighted-score (review-count uint) (average-rating uint))
  (let
    (
      (review-weight (if (>= review-count u10) u100 (* review-count u10)))
      (rating-weight (* average-rating u10))
    )
    (+ initial-reputation review-weight rating-weight)
  )
)

;; Validate rating is within range
(define-private (is-valid-rating (rating uint))
  (and (>= rating min-rating) (<= rating max-rating))
)

;; Validate review text length
(define-private (is-valid-review-length (review-text (string-utf8 1000)))
  (let ((length (len review-text)))
    (and (>= length min-review-length) (<= length max-review-length))
  )
)

;; Check if provider exists
(define-private (provider-exists (provider principal))
  (is-some (map-get? providers provider))
)

;; Update provider statistics after a new review
(define-private (update-provider-statistics (provider principal) (new-rating uint) (current-block uint))
  (let
    (
      (current-stats (default-to
        {
          total-reviews: u0,
          average-rating: u0,
          five-star-count: u0,
          one-star-count: u0,
          last-review-block: u0,
          reputation-score: initial-reputation
        }
        (map-get? provider-stats provider)
      ))
      (new-total (+ (get total-reviews current-stats) u1))
      (new-average (/ (+ (* (get average-rating current-stats) (get total-reviews current-stats)) new-rating) new-total))
      (new-five-star (if (>= new-rating u9) (+ (get five-star-count current-stats) u1) (get five-star-count current-stats)))
      (new-one-star (if (<= new-rating u2) (+ (get one-star-count current-stats) u1) (get one-star-count current-stats)))
      (new-reputation (calculate-weighted-score new-total new-average))
    )
    (map-set provider-stats provider
      {
        total-reviews: new-total,
        average-rating: new-average,
        five-star-count: new-five-star,
        one-star-count: new-one-star,
        last-review-block: current-block,
        reputation-score: new-reputation
      }
    )
  )
)

;; Public Functions

;; Register as a healthcare provider
(define-public (register-provider (name (string-ascii 100)) (specialty (string-ascii 100)) (credentials (string-ascii 200)))
  (let 
    (
      (caller tx-sender)
      (current-block stacks-block-height)
    )
    (asserts! (not (provider-exists caller)) err-already-exists)
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (> (len specialty) u0) err-invalid-input)
    
    (map-set providers caller
      {
        name: name,
        specialty: specialty,
        credentials: credentials,
        registration-block: current-block,
        verified: false,
        active: true,
        total-consultations: u0,
        verification-date: none
      }
    )
    
    (var-set total-providers (+ (var-get total-providers) u1))
    (ok true)
  )
)

;; Update provider information
(define-public (update-provider-info (name (string-ascii 100)) (specialty (string-ascii 100)) (credentials (string-ascii 200)))
  (let 
    (
      (caller tx-sender)
      (provider-data (unwrap! (map-get? providers caller) err-not-found))
    )
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (> (len specialty) u0) err-invalid-input)
    
    (map-set providers caller
      (merge provider-data
        {
          name: name,
          specialty: specialty,
          credentials: credentials
        }
      )
    )
    (ok true)
  )
)

;; Submit a review for a provider
(define-public (submit-review (provider principal) (rating uint) (review-text (string-utf8 1000)))
  (let 
    (
      (reviewer tx-sender)
      (current-block stacks-block-height)
    )
    (asserts! (not (is-eq reviewer provider)) err-invalid-input)
    (asserts! (provider-exists provider) err-not-found)
    (asserts! (is-valid-rating rating) err-invalid-rating)
    (asserts! (is-valid-review-length review-text) err-invalid-input)
    (asserts! (is-none (map-get? user-reviews { user: reviewer, provider: provider })) err-already-reviewed)
    
    ;; Store the review
    (map-set reviews
      { reviewer: reviewer, provider: provider }
      {
        rating: rating,
        review-text: review-text,
        timestamp: current-block,
        consultation-verified: false,
        helpful-count: u0,
        flagged: false,
        flag-reason: none
      }
    )
    
    ;; Mark that this user has reviewed this provider
    (map-set user-reviews { user: reviewer, provider: provider } true)
    
    ;; Update statistics
    (update-provider-statistics provider rating current-block)
    
    (var-set total-reviews (+ (var-get total-reviews) u1))
    (ok true)
  )
)

;; Record a consultation
(define-public (record-consultation (provider principal) (consultation-type (string-ascii 50)))
  (let
    (
      (patient tx-sender)
      (provider-data (unwrap! (map-get? providers provider) err-not-found))
      (consultation-count (default-to u0 (map-get? provider-consultation-counter provider)))
      (new-consultation-id (+ consultation-count u1))
      (current-block stacks-block-height)
    )
    (asserts! (not (is-eq patient provider)) err-invalid-input)
    (asserts! (get active provider-data) err-invalid-input)
    
    (map-set consultations
      { patient: patient, provider: provider, consultation-id: new-consultation-id }
      {
        date: current-block,
        completed: true,
        reviewed: false,
        consultation-type: consultation-type,
        notes: none
      }
    )
    
    ;; Update provider consultation counter
    (map-set provider-consultation-counter provider new-consultation-id)
    
    ;; Update provider total consultations
    (map-set providers provider
      (merge provider-data
        { total-consultations: (+ (get total-consultations provider-data) u1) }
      )
    )
    
    (var-set total-consultations (+ (var-get total-consultations) u1))
    (ok new-consultation-id)
  )
)

;; Add notes to a consultation (patient only)
(define-public (add-consultation-notes (provider principal) (consultation-id uint) (notes (string-utf8 500)))
  (let
    (
      (patient tx-sender)
      (consultation-key { patient: patient, provider: provider, consultation-id: consultation-id })
      (consultation-data (unwrap! (map-get? consultations consultation-key) err-not-found))
    )
    (map-set consultations consultation-key
      (merge consultation-data { notes: (some notes) })
    )
    (ok true)
  )
)

;; Flag a review as inappropriate
(define-public (flag-review (reviewer principal) (provider principal) (reason (string-utf8 200)))
  (let
    (
      (review-key { reviewer: reviewer, provider: provider })
      (review-data (unwrap! (map-get? reviews review-key) err-not-found))
    )
    (map-set reviews review-key
      (merge review-data
        {
          flagged: true,
          flag-reason: (some reason)
        }
      )
    )
    (ok true)
  )
)

;; Mark a review as helpful
(define-public (mark-review-helpful (reviewer principal) (provider principal))
  (let
    (
      (voter tx-sender)
      (review-key { reviewer: reviewer, provider: provider })
      (review-data (unwrap! (map-get? reviews review-key) err-not-found))
      (vote-key { voter: voter, reviewer: reviewer, provider: provider })
    )
    (asserts! (is-none (map-get? review-helpful-votes vote-key)) err-already-exists)
    
    ;; Record the vote
    (map-set review-helpful-votes vote-key true)
    
    ;; Increment helpful count
    (map-set reviews review-key
      (merge review-data
        { helpful-count: (+ (get helpful-count review-data) u1) }
      )
    )
    (ok true)
  )
)

;; Update provider verification status (owner only)
(define-public (update-verification-status (provider principal) (verified bool))
  (let 
    (
      (provider-data (unwrap! (map-get? providers provider) err-not-found))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set providers provider
      (merge provider-data
        {
          verified: verified,
          verification-date: (if verified (some current-block) none)
        }
      )
    )
    (ok true)
  )
)

;; Set provider active status
(define-public (set-provider-active-status (active bool))
  (let
    (
      (provider tx-sender)
      (provider-data (unwrap! (map-get? providers provider) err-not-found))
    )
    (map-set providers provider
      (merge provider-data { active: active })
    )
    (ok true)
  )
)

;; Mark consultation as reviewed
(define-public (mark-consultation-reviewed (provider principal) (consultation-id uint))
  (let
    (
      (patient tx-sender)
      (consultation-key { patient: patient, provider: provider, consultation-id: consultation-id })
      (consultation-data (unwrap! (map-get? consultations consultation-key) err-not-found))
    )
    (map-set consultations consultation-key
      (merge consultation-data { reviewed: true })
    )
    (ok true)
  )
)

;; Read-Only Functions

;; Get provider profile
(define-read-only (get-provider (provider principal))
  (ok (map-get? providers provider))
)

;; Get review details
(define-read-only (get-review (reviewer principal) (provider principal))
  (ok (map-get? reviews { reviewer: reviewer, provider: provider }))
)

;; Get consultation details
(define-read-only (get-consultation (patient principal) (provider principal) (consultation-id uint))
  (ok (map-get? consultations { patient: patient, provider: provider, consultation-id: consultation-id }))
)

;; Get provider statistics
(define-read-only (get-provider-stats (provider principal))
  (ok (map-get? provider-stats provider))
)

;; Calculate current reputation score
(define-read-only (calculate-reputation-score (provider principal))
  (let
    (
      (stats (unwrap! (map-get? provider-stats provider) err-not-found))
    )
    (ok (get reputation-score stats))
  )
)

;; Check if user has already reviewed a provider
(define-read-only (has-reviewed (user principal) (provider principal))
  (ok (default-to false (map-get? user-reviews { user: user, provider: provider })))
)

;; Get total number of reviews for a provider
(define-read-only (get-provider-review-count (provider principal))
  (ok (get total-reviews (default-to
    {
      total-reviews: u0,
      average-rating: u0,
      five-star-count: u0,
      one-star-count: u0,
      last-review-block: u0,
      reputation-score: initial-reputation
    }
    (map-get? provider-stats provider)
  )))
)

;; Get total providers in system
(define-read-only (get-total-providers)
  (ok (var-get total-providers))
)

;; Get total reviews in system
(define-read-only (get-total-reviews)
  (ok (var-get total-reviews))
)

;; Get total consultations in system
(define-read-only (get-total-consultations)
  (ok (var-get total-consultations))
)

;; Check if user voted a review as helpful
(define-read-only (has-voted-helpful (voter principal) (reviewer principal) (provider principal))
  (ok (default-to false (map-get? review-helpful-votes { voter: voter, reviewer: reviewer, provider: provider })))
)

;; Get provider's consultation count
(define-read-only (get-provider-consultation-count (provider principal))
  (ok (default-to u0 (map-get? provider-consultation-counter provider)))
)

;; Verify if provider is active and verified
(define-read-only (is-provider-active-and-verified (provider principal))
  (match (map-get? providers provider)
    provider-data (ok (and (get active provider-data) (get verified provider-data)))
    err-not-found
  )
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)

