
;; title: intelligent-fingering-generation
;; version: 1.0.0
;; summary: Analyzes musical passages and generates optimal fingering suggestions for clarinet players
;; description: This contract manages passage analysis considering register transitions, speed requirements,
;;              articulation patterns, and generates multiple fingering options ranked by difficulty and suitability.
;;              It adapts recommendations based on clarinet system and learns from user feedback.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-passage (err u101))
(define-constant err-passage-not-found (err u102))
(define-constant err-invalid-fingering (err u103))
(define-constant err-fingering-not-found (err u104))
(define-constant err-already-rated (err u105))
(define-constant err-invalid-rating (err u106))
(define-constant err-invalid-system (err u107))

;; Clarinet system types: 1=Boehm, 2=Oehler, 3=Albert
(define-constant system-boehm u1)
(define-constant system-oehler u2)
(define-constant system-albert u3)

;; Register types: 1=Chalumeau, 2=Clarion, 3=Altissimo
(define-constant register-chalumeau u1)
(define-constant register-clarion u2)
(define-constant register-altissimo u3)

;; Data Variables
(define-data-var passage-nonce uint u0)
(define-data-var fingering-nonce uint u0)
(define-data-var total-passages uint u0)
(define-data-var total-fingerings uint u0)

;; Data Maps

;; Stores musical passage data with analysis parameters
(define-map passages
  { passage-id: uint }
  {
    creator: principal,
    notes: (string-utf8 500),
    tempo: uint,
    register: uint,
    articulation: (string-utf8 50),
    difficulty-score: uint,
    system-type: uint,
    created-at: uint,
    active: bool
  }
)

;; Stores fingering recommendations for passages
(define-map fingering-recommendations
  { fingering-id: uint }
  {
    passage-id: uint,
    fingering-sequence: (string-utf8 1000),
    difficulty-rating: uint,
    speed-rating: uint,
    ergonomic-rating: uint,
    system-compatibility: uint,
    alternative-type: (string-utf8 50),
    total-rating: uint,
    created-by: principal,
    usage-count: uint
  }
)

;; Maps passages to their fingering recommendations
(define-map passage-fingerings
  { passage-id: uint, fingering-index: uint }
  { fingering-id: uint }
)

;; Tracks user ratings for fingerings
(define-map user-fingering-ratings
  { user: principal, fingering-id: uint }
  { rating: uint, timestamp: uint }
)

;; Stores user preferences and learning data
(define-map user-profiles
  { user: principal }
  {
    preferred-system: uint,
    hand-size: uint,
    experience-level: uint,
    total-ratings: uint,
    joined-at: uint
  }
)

;; Tracks fingering feedback for machine learning
(define-map fingering-feedback
  { fingering-id: uint }
  {
    total-ratings: uint,
    average-rating: uint,
    positive-count: uint,
    negative-count: uint
  }
)

;; Public Functions

;; Create a new musical passage for analysis
(define-public (create-passage (notes (string-utf8 500)) (tempo uint) (register uint) 
                               (articulation (string-utf8 50)) (system-type uint))
  (let
    (
      (passage-id (+ (var-get passage-nonce) u1))
      (difficulty (calculate-difficulty-score tempo register))
    )
    ;; Validate inputs
    (asserts! (and (> (len notes) u0) (<= (len notes) u500)) err-invalid-passage)
    (asserts! (and (>= register u1) (<= register u3)) err-invalid-passage)
    (asserts! (and (>= system-type u1) (<= system-type u3)) err-invalid-system)
    (asserts! (> tempo u0) err-invalid-passage)
    
    ;; Store passage
    (map-set passages
      { passage-id: passage-id }
      {
        creator: tx-sender,
        notes: notes,
        tempo: tempo,
        register: register,
        articulation: articulation,
        difficulty-score: difficulty,
        system-type: system-type,
        created-at: stacks-block-height,
        active: true
      }
    )
    
    ;; Update counters
    (var-set passage-nonce passage-id)
    (var-set total-passages (+ (var-get total-passages) u1))
    
    (ok passage-id)
  )
)

;; Generate a fingering recommendation for a passage
(define-public (add-fingering-recommendation (passage-id uint) (fingering-sequence (string-utf8 1000))
                                            (difficulty-rating uint) (speed-rating uint) 
                                            (ergonomic-rating uint) (alternative-type (string-utf8 50)))
  (let
    (
      (passage (unwrap! (map-get? passages { passage-id: passage-id }) err-passage-not-found))
      (fingering-id (+ (var-get fingering-nonce) u1))
      (system-compat (get system-type passage))
      (total-rating (+ (+ difficulty-rating speed-rating) ergonomic-rating))
    )
    ;; Validate inputs
    (asserts! (> (len fingering-sequence) u0) err-invalid-fingering)
    (asserts! (and (<= difficulty-rating u10) (<= speed-rating u10) (<= ergonomic-rating u10)) err-invalid-rating)
    
    ;; Store fingering recommendation
    (map-set fingering-recommendations
      { fingering-id: fingering-id }
      {
        passage-id: passage-id,
        fingering-sequence: fingering-sequence,
        difficulty-rating: difficulty-rating,
        speed-rating: speed-rating,
        ergonomic-rating: ergonomic-rating,
        system-compatibility: system-compat,
        alternative-type: alternative-type,
        total-rating: total-rating,
        created-by: tx-sender,
        usage-count: u0
      }
    )
    
    ;; Initialize feedback tracking
    (map-set fingering-feedback
      { fingering-id: fingering-id }
      {
        total-ratings: u0,
        average-rating: u0,
        positive-count: u0,
        negative-count: u0
      }
    )
    
    ;; Update counters
    (var-set fingering-nonce fingering-id)
    (var-set total-fingerings (+ (var-get total-fingerings) u1))
    
    (ok fingering-id)
  )
)

;; Rate a fingering recommendation (1-10 scale)
(define-public (rate-fingering (fingering-id uint) (rating uint))
  (let
    (
      (fingering (unwrap! (map-get? fingering-recommendations { fingering-id: fingering-id }) err-fingering-not-found))
      (existing-rating (map-get? user-fingering-ratings { user: tx-sender, fingering-id: fingering-id }))
      (feedback (unwrap! (map-get? fingering-feedback { fingering-id: fingering-id }) err-fingering-not-found))
    )
    ;; Validate rating
    (asserts! (and (>= rating u1) (<= rating u10)) err-invalid-rating)
    (asserts! (is-none existing-rating) err-already-rated)
    
    ;; Store user rating
    (map-set user-fingering-ratings
      { user: tx-sender, fingering-id: fingering-id }
      { rating: rating, timestamp: stacks-block-height }
    )
    
    ;; Update feedback statistics
    (let
      (
        (new-total (+ (get total-ratings feedback) u1))
        (is-positive (>= rating u7))
        (new-positive (if is-positive (+ (get positive-count feedback) u1) (get positive-count feedback)))
        (new-negative (if (not is-positive) (+ (get negative-count feedback) u1) (get negative-count feedback)))
        (new-average (/ (+ (* (get average-rating feedback) (get total-ratings feedback)) rating) new-total))
      )
      (map-set fingering-feedback
        { fingering-id: fingering-id }
        {
          total-ratings: new-total,
          average-rating: new-average,
          positive-count: new-positive,
          negative-count: new-negative
        }
      )
    )
    
    ;; Update user profile
    (match (map-get? user-profiles { user: tx-sender })
      profile (map-set user-profiles
                { user: tx-sender }
                (merge profile { total-ratings: (+ (get total-ratings profile) u1) }))
      true
    )
    
    (ok true)
  )
)

;; Create or update user profile
(define-public (set-user-profile (preferred-system uint) (hand-size uint) (experience-level uint))
  (begin
    (asserts! (and (>= preferred-system u1) (<= preferred-system u3)) err-invalid-system)
    (asserts! (and (>= hand-size u1) (<= hand-size u10)) err-invalid-rating)
    (asserts! (and (>= experience-level u1) (<= experience-level u10)) err-invalid-rating)
    
    (match (map-get? user-profiles { user: tx-sender })
      profile (map-set user-profiles
                { user: tx-sender }
                (merge profile {
                  preferred-system: preferred-system,
                  hand-size: hand-size,
                  experience-level: experience-level
                }))
      (map-set user-profiles
        { user: tx-sender }
        {
          preferred-system: preferred-system,
          hand-size: hand-size,
          experience-level: experience-level,
          total-ratings: u0,
          joined-at: stacks-block-height
        })
    )
    (ok true)
  )
)

;; Increment usage count for a fingering
(define-public (use-fingering (fingering-id uint))
  (let
    (
      (fingering (unwrap! (map-get? fingering-recommendations { fingering-id: fingering-id }) err-fingering-not-found))
    )
    (map-set fingering-recommendations
      { fingering-id: fingering-id }
      (merge fingering { usage-count: (+ (get usage-count fingering) u1) })
    )
    (ok true)
  )
)

;; Read-Only Functions

;; Get passage details
(define-read-only (get-passage (passage-id uint))
  (ok (map-get? passages { passage-id: passage-id }))
)

;; Get fingering recommendation details
(define-read-only (get-fingering (fingering-id uint))
  (ok (map-get? fingering-recommendations { fingering-id: fingering-id }))
)

;; Get fingering feedback statistics
(define-read-only (get-fingering-feedback (fingering-id uint))
  (ok (map-get? fingering-feedback { fingering-id: fingering-id }))
)

;; Get user profile
(define-read-only (get-user-profile (user principal))
  (ok (map-get? user-profiles { user: user }))
)

;; Get total number of passages
(define-read-only (get-total-passages)
  (ok (var-get total-passages))
)

;; Get total number of fingerings
(define-read-only (get-total-fingerings)
  (ok (var-get total-fingerings))
)

;; Check if user has rated a fingering
(define-read-only (get-user-rating (user principal) (fingering-id uint))
  (ok (map-get? user-fingering-ratings { user: user, fingering-id: fingering-id }))
)

;; Private Functions

;; Calculate difficulty score based on tempo and register
(define-private (calculate-difficulty-score (tempo uint) (register uint))
  (let
    (
      (tempo-factor (if (> tempo u120) u3 (if (> tempo u80) u2 u1)))
      (register-factor register)
    )
    (+ tempo-factor register-factor)
  )
)

