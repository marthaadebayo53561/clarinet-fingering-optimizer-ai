
;; title: ergonomic-analysis-and-injury-prevention
;; version: 1.0.0
;; summary: Analyzes hand strain metrics and provides injury prevention recommendations for clarinet players
;; description: This contract calculates hand strain metrics based on finger stretches and rapid movements,
;;              identifies potentially injurious fingering sequences, provides warm-up exercises,
;;              creates practice schedules, and integrates ergonomic analysis for safer playing.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-sequence (err u201))
(define-constant err-sequence-not-found (err u202))
(define-constant err-invalid-metrics (err u203))
(define-constant err-invalid-exercise (err u204))
(define-constant err-exercise-not-found (err u205))
(define-constant err-invalid-schedule (err u206))
(define-constant err-schedule-not-found (err u207))
(define-constant err-invalid-analysis (err u208))

;; Strain level thresholds
(define-constant strain-low u3)
(define-constant strain-medium u6)
(define-constant strain-high u9)

;; Risk levels
(define-constant risk-safe u1)
(define-constant risk-moderate u2)
(define-constant risk-high u3)
(define-constant risk-dangerous u4)

;; Data Variables
(define-data-var sequence-nonce uint u0)
(define-data-var exercise-nonce uint u0)
(define-data-var schedule-nonce uint u0)
(define-data-var analysis-nonce uint u0)
(define-data-var total-sequences uint u0)
(define-data-var total-exercises uint u0)

;; Data Maps

;; Stores fingering sequences with strain metrics
(define-map fingering-sequences
  { sequence-id: uint }
  {
    creator: principal,
    sequence: (string-utf8 1000),
    finger-stretch-score: uint,
    rapid-movement-score: uint,
    hand-position-score: uint,
    total-strain: uint,
    risk-level: uint,
    created-at: uint,
    flagged: bool
  }
)

;; Stores safer alternative fingerings for risky sequences
(define-map safer-alternatives
  { original-sequence-id: uint, alternative-index: uint }
  {
    alternative-sequence: (string-utf8 1000),
    strain-reduction: uint,
    difficulty-increase: uint,
    recommended-by: principal,
    adoption-count: uint
  }
)

;; Stores warm-up exercises targeting specific muscle groups
(define-map warmup-exercises
  { exercise-id: uint }
  {
    name: (string-utf8 100),
    description: (string-utf8 500),
    target-muscles: (string-utf8 200),
    duration-minutes: uint,
    difficulty-level: uint,
    created-by: principal,
    effectiveness-rating: uint,
    usage-count: uint
  }
)

;; Maps fingering sequences to recommended warm-up exercises
(define-map sequence-exercise-mapping
  { sequence-id: uint, exercise-id: uint }
  { relevance-score: uint }
)

;; Stores personalized practice schedules
(define-map practice-schedules
  { schedule-id: uint }
  {
    user: principal,
    week-number: uint,
    daily-duration: uint,
    intensity-level: uint,
    focus-areas: (string-utf8 300),
    rest-days: uint,
    created-at: uint,
    completed: bool
  }
)

;; Tracks user ergonomic data from motion capture
(define-map ergonomic-analyses
  { analysis-id: uint }
  {
    user: principal,
    hand-position-data: (string-utf8 500),
    wrist-angle: uint,
    finger-extension: uint,
    thumb-position: uint,
    overall-ergonomics: uint,
    timestamp: uint,
    improvements-suggested: (string-utf8 500)
  }
)

;; Stores injury reports and prevention tracking
(define-map injury-reports
  { user: principal, report-id: uint }
  {
    injury-type: (string-utf8 100),
    severity: uint,
    related-sequence-id: uint,
    reported-at: uint,
    resolved: bool
  }
)

;; Tracks user progress and injury prevention metrics
(define-map user-health-metrics
  { user: principal }
  {
    total-practice-hours: uint,
    injury-count: uint,
    current-strain-level: uint,
    rest-days-taken: uint,
    last-practice: uint,
    improvement-score: uint
  }
)

;; Public Functions

;; Analyze and store a fingering sequence with strain metrics
(define-public (analyze-sequence (sequence (string-utf8 1000)) (finger-stretch uint) 
                                (rapid-movement uint) (hand-position uint))
  (let
    (
      (sequence-id (+ (var-get sequence-nonce) u1))
      (total-strain (+ (+ finger-stretch rapid-movement) hand-position))
      (risk-level (calculate-risk-level total-strain))
      (is-flagged (>= risk-level risk-high))
    )
    ;; Validate inputs
    (asserts! (> (len sequence) u0) err-invalid-sequence)
    (asserts! (and (<= finger-stretch u10) (<= rapid-movement u10) (<= hand-position u10)) err-invalid-metrics)
    
    ;; Store sequence analysis
    (map-set fingering-sequences
      { sequence-id: sequence-id }
      {
        creator: tx-sender,
        sequence: sequence,
        finger-stretch-score: finger-stretch,
        rapid-movement-score: rapid-movement,
        hand-position-score: hand-position,
        total-strain: total-strain,
        risk-level: risk-level,
        created-at: stacks-block-height,
        flagged: is-flagged
      }
    )
    
    ;; Update counters
    (var-set sequence-nonce sequence-id)
    (var-set total-sequences (+ (var-get total-sequences) u1))
    
    ;; Update user health metrics
    (update-user-strain-level tx-sender total-strain)
    
    (ok sequence-id)
  )
)

;; Add a safer alternative for a risky fingering sequence
(define-public (add-safer-alternative (original-sequence-id uint) (alternative-sequence (string-utf8 1000))
                                      (strain-reduction uint) (difficulty-increase uint))
  (let
    (
      (original (unwrap! (map-get? fingering-sequences { sequence-id: original-sequence-id }) err-sequence-not-found))
      (alternative-count (get-alternative-count original-sequence-id))
    )
    ;; Validate inputs
    (asserts! (> (len alternative-sequence) u0) err-invalid-sequence)
    (asserts! (and (<= strain-reduction u10) (<= difficulty-increase u10)) err-invalid-metrics)
    (asserts! (get flagged original) err-invalid-sequence)
    
    ;; Store alternative
    (map-set safer-alternatives
      { original-sequence-id: original-sequence-id, alternative-index: alternative-count }
      {
        alternative-sequence: alternative-sequence,
        strain-reduction: strain-reduction,
        difficulty-increase: difficulty-increase,
        recommended-by: tx-sender,
        adoption-count: u0
      }
    )
    
    (ok true)
  )
)

;; Create a new warm-up exercise
(define-public (create-warmup-exercise (name (string-utf8 100)) (description (string-utf8 500))
                                       (target-muscles (string-utf8 200)) (duration uint) (difficulty uint))
  (let
    (
      (exercise-id (+ (var-get exercise-nonce) u1))
    )
    ;; Validate inputs
    (asserts! (and (> (len name) u0) (> (len description) u0)) err-invalid-exercise)
    (asserts! (and (> duration u0) (<= duration u60)) err-invalid-exercise)
    (asserts! (and (>= difficulty u1) (<= difficulty u10)) err-invalid-metrics)
    
    ;; Store exercise
    (map-set warmup-exercises
      { exercise-id: exercise-id }
      {
        name: name,
        description: description,
        target-muscles: target-muscles,
        duration-minutes: duration,
        difficulty-level: difficulty,
        created-by: tx-sender,
        effectiveness-rating: u5,
        usage-count: u0
      }
    )
    
    ;; Update counters
    (var-set exercise-nonce exercise-id)
    (var-set total-exercises (+ (var-get total-exercises) u1))
    
    (ok exercise-id)
  )
)

;; Link an exercise to a fingering sequence
(define-public (link-exercise-to-sequence (sequence-id uint) (exercise-id uint) (relevance uint))
  (let
    (
      (sequence (unwrap! (map-get? fingering-sequences { sequence-id: sequence-id }) err-sequence-not-found))
      (exercise (unwrap! (map-get? warmup-exercises { exercise-id: exercise-id }) err-exercise-not-found))
    )
    (asserts! (and (>= relevance u1) (<= relevance u10)) err-invalid-metrics)
    
    (map-set sequence-exercise-mapping
      { sequence-id: sequence-id, exercise-id: exercise-id }
      { relevance-score: relevance }
    )
    
    (ok true)
  )
)

;; Create a progressive practice schedule
(define-public (create-practice-schedule (week-number uint) (daily-duration uint) 
                                         (intensity uint) (focus-areas (string-utf8 300)) (rest-days uint))
  (let
    (
      (schedule-id (+ (var-get schedule-nonce) u1))
    )
    ;; Validate inputs
    (asserts! (and (> daily-duration u0) (<= daily-duration u480)) err-invalid-schedule)
    (asserts! (and (>= intensity u1) (<= intensity u10)) err-invalid-metrics)
    (asserts! (<= rest-days u7) err-invalid-schedule)
    
    ;; Store schedule
    (map-set practice-schedules
      { schedule-id: schedule-id }
      {
        user: tx-sender,
        week-number: week-number,
        daily-duration: daily-duration,
        intensity-level: intensity,
        focus-areas: focus-areas,
        rest-days: rest-days,
        created-at: stacks-block-height,
        completed: false
      }
    )
    
    (var-set schedule-nonce schedule-id)
    
    (ok schedule-id)
  )
)

;; Record ergonomic analysis from motion capture
(define-public (record-ergonomic-analysis (hand-position (string-utf8 500)) (wrist-angle uint)
                                          (finger-extension uint) (thumb-position uint) 
                                          (improvements (string-utf8 500)))
  (let
    (
      (analysis-id (+ (var-get analysis-nonce) u1))
      (overall-score (calculate-ergonomic-score wrist-angle finger-extension thumb-position))
    )
    ;; Validate inputs
    (asserts! (and (<= wrist-angle u180) (<= finger-extension u100) (<= thumb-position u100)) err-invalid-analysis)
    
    ;; Store analysis
    (map-set ergonomic-analyses
      { analysis-id: analysis-id }
      {
        user: tx-sender,
        hand-position-data: hand-position,
        wrist-angle: wrist-angle,
        finger-extension: finger-extension,
        thumb-position: thumb-position,
        overall-ergonomics: overall-score,
        timestamp: stacks-block-height,
        improvements-suggested: improvements
      }
    )
    
    (var-set analysis-nonce analysis-id)
    
    (ok analysis-id)
  )
)

;; Report an injury
(define-public (report-injury (injury-type (string-utf8 100)) (severity uint) (related-sequence-id uint))
  (let
    (
      (user-metrics (default-to 
        { total-practice-hours: u0, injury-count: u0, current-strain-level: u0, 
          rest-days-taken: u0, last-practice: u0, improvement-score: u5 }
        (map-get? user-health-metrics { user: tx-sender })))
      (report-count (get injury-count user-metrics))
    )
    (asserts! (and (>= severity u1) (<= severity u10)) err-invalid-metrics)
    
    ;; Store injury report
    (map-set injury-reports
      { user: tx-sender, report-id: report-count }
      {
        injury-type: injury-type,
        severity: severity,
        related-sequence-id: related-sequence-id,
        reported-at: stacks-block-height,
        resolved: false
      }
    )
    
    ;; Update user health metrics
    (map-set user-health-metrics
      { user: tx-sender }
      (merge user-metrics { injury-count: (+ report-count u1) })
    )
    
    (ok true)
  )
)

;; Mark practice schedule as completed
(define-public (complete-schedule (schedule-id uint))
  (let
    (
      (schedule (unwrap! (map-get? practice-schedules { schedule-id: schedule-id }) err-schedule-not-found))
    )
    (asserts! (is-eq (get user schedule) tx-sender) err-owner-only)
    
    (map-set practice-schedules
      { schedule-id: schedule-id }
      (merge schedule { completed: true })
    )
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get fingering sequence analysis
(define-read-only (get-sequence-analysis (sequence-id uint))
  (ok (map-get? fingering-sequences { sequence-id: sequence-id }))
)

;; Get safer alternative for a sequence
(define-read-only (get-safer-alternative (original-sequence-id uint) (alternative-index uint))
  (ok (map-get? safer-alternatives { original-sequence-id: original-sequence-id, alternative-index: alternative-index }))
)

;; Get warm-up exercise details
(define-read-only (get-warmup-exercise (exercise-id uint))
  (ok (map-get? warmup-exercises { exercise-id: exercise-id }))
)

;; Get practice schedule
(define-read-only (get-practice-schedule (schedule-id uint))
  (ok (map-get? practice-schedules { schedule-id: schedule-id }))
)

;; Get ergonomic analysis
(define-read-only (get-ergonomic-analysis (analysis-id uint))
  (ok (map-get? ergonomic-analyses { analysis-id: analysis-id }))
)

;; Get user health metrics
(define-read-only (get-user-health-metrics (user principal))
  (ok (map-get? user-health-metrics { user: user }))
)

;; Get total sequences analyzed
(define-read-only (get-total-sequences)
  (ok (var-get total-sequences))
)

;; Get total exercises created
(define-read-only (get-total-exercises)
  (ok (var-get total-exercises))
)

;; Check if sequence is flagged as risky
(define-read-only (is-sequence-risky (sequence-id uint))
  (match (map-get? fingering-sequences { sequence-id: sequence-id })
    sequence (ok (get flagged sequence))
    (ok false)
  )
)

;; Private Functions

;; Calculate risk level from total strain
(define-private (calculate-risk-level (total-strain uint))
  (if (<= total-strain strain-low)
    risk-safe
    (if (<= total-strain strain-medium)
      risk-moderate
      (if (<= total-strain strain-high)
        risk-high
        risk-dangerous
      )
    )
  )
)

;; Calculate overall ergonomic score
(define-private (calculate-ergonomic-score (wrist-angle uint) (finger-extension uint) (thumb-position uint))
  (let
    (
      (ideal-wrist u90)
      (ideal-extension u50)
      (ideal-thumb u50)
      (wrist-deviation (if (> wrist-angle ideal-wrist) (- wrist-angle ideal-wrist) (- ideal-wrist wrist-angle)))
      (extension-deviation (if (> finger-extension ideal-extension) (- finger-extension ideal-extension) (- ideal-extension finger-extension)))
      (thumb-deviation (if (> thumb-position ideal-thumb) (- thumb-position ideal-thumb) (- ideal-thumb thumb-position)))
      (total-deviation (+ (+ wrist-deviation extension-deviation) thumb-deviation))
    )
    (if (<= total-deviation u30) u10
      (if (<= total-deviation u60) u7
        (if (<= total-deviation u90) u5
          u3
        )
      )
    )
  )
)

;; Get count of alternatives for a sequence
(define-private (get-alternative-count (sequence-id uint))
  (let
    (
      (alt-0 (map-get? safer-alternatives { original-sequence-id: sequence-id, alternative-index: u0 }))
      (alt-1 (map-get? safer-alternatives { original-sequence-id: sequence-id, alternative-index: u1 }))
      (alt-2 (map-get? safer-alternatives { original-sequence-id: sequence-id, alternative-index: u2 }))
    )
    (if (is-some alt-2) u3
      (if (is-some alt-1) u2
        (if (is-some alt-0) u1 u0)
      )
    )
  )
)

;; Update user's current strain level
(define-private (update-user-strain-level (user principal) (new-strain uint))
  (let
    (
      (current-metrics (default-to 
        { total-practice-hours: u0, injury-count: u0, current-strain-level: u0,
          rest-days-taken: u0, last-practice: u0, improvement-score: u5 }
        (map-get? user-health-metrics { user: user })))
    )
    (map-set user-health-metrics
      { user: user }
      (merge current-metrics { current-strain-level: new-strain, last-practice: stacks-block-height })
    )
  )
)

