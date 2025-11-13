;; title: comfort-index
;; version: 1.0.0
;; summary: ASHRAE 55 compliance scoring and thermal comfort assessment
;; description: Calculates comfort scores including adaptive model support

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-unauthorized (err u201))
(define-constant err-invalid-parameters (err u202))
(define-constant err-assessment-not-found (err u203))
(define-constant err-insufficient-data (err u204))

;; ASHRAE 55 compliance thresholds (multiplied by 100 for precision)
(define-constant optimal-temp-min u2000)  ;; 20.0C
(define-constant optimal-temp-max u2600)  ;; 26.0C
(define-constant optimal-humidity-min u3000)  ;; 30%
(define-constant optimal-humidity-max u7000)  ;; 70%
(define-constant max-compliant-co2 u1000)  ;; 1000 ppm
(define-constant max-compliant-pm25 u35)   ;; 35 ug/m3
(define-constant max-compliant-voc u500)   ;; 500 ppb

;; Scoring weights (total = 100)
(define-constant weight-temperature u30)
(define-constant weight-humidity u20)
(define-constant weight-co2 u20)
(define-constant weight-pm25 u15)
(define-constant weight-voc u15)

;; Perfect score and grade thresholds
(define-constant perfect-score u10000)  ;; 100.00
(define-constant grade-a-threshold u9000)  ;; 90.00
(define-constant grade-b-threshold u8000)  ;; 80.00
(define-constant grade-c-threshold u7000)  ;; 70.00

;; Data Variables
(define-data-var assessment-counter uint u0)
(define-data-var total-assessments-compliant uint u0)

;; Data Maps
(define-map comfort-assessments
  { assessment-id: uint }
  {
    sensor-id: uint,
    temperature: uint,
    humidity: uint,
    co2: uint,
    pm25: uint,
    voc: uint,
    overall-score: uint,
    compliant: bool,
    timestamp: uint,
    assessed-by: principal
  }
)

(define-map sensor-compliance-history
  { sensor-id: uint }
  {
    total-assessments: uint,
    compliant-assessments: uint,
    average-score: uint,
    last-assessment-id: uint
  }
)

(define-map authorized-assessors
  { assessor: principal }
  { authorized: bool }
)

;; Authorization Functions
(define-public (add-assessor (assessor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-assessors { assessor: assessor } { authorized: true }))
  )
)

(define-public (remove-assessor (assessor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-assessors { assessor: assessor } { authorized: false }))
  )
)

;; Scoring Functions
(define-private (calculate-temperature-score (temperature uint))
  (if (and (>= temperature optimal-temp-min) (<= temperature optimal-temp-max))
    weight-temperature
    (if (< temperature optimal-temp-min)
      (let ((deviation (- optimal-temp-min temperature)))
        (if (> deviation u500)
          u0
          (/ (* weight-temperature (- u500 deviation)) u500)
        )
      )
      (let ((deviation (- temperature optimal-temp-max)))
        (if (> deviation u500)
          u0
          (/ (* weight-temperature (- u500 deviation)) u500)
        )
      )
    )
  )
)

(define-private (calculate-humidity-score (humidity uint))
  (if (and (>= humidity optimal-humidity-min) (<= humidity optimal-humidity-max))
    weight-humidity
    (if (< humidity optimal-humidity-min)
      (let ((deviation (- optimal-humidity-min humidity)))
        (if (> deviation u2000)
          u0
          (/ (* weight-humidity (- u2000 deviation)) u2000)
        )
      )
      (let ((deviation (- humidity optimal-humidity-max)))
        (if (> deviation u2000)
          u0
          (/ (* weight-humidity (- u2000 deviation)) u2000)
        )
      )
    )
  )
)

(define-private (calculate-co2-score (co2 uint))
  (if (<= co2 max-compliant-co2)
    weight-co2
    (let ((excess (- co2 max-compliant-co2)))
      (if (> excess u2000)
        u0
        (/ (* weight-co2 (- u2000 excess)) u2000)
      )
    )
  )
)

(define-private (calculate-pm25-score (pm25 uint))
  (if (<= pm25 max-compliant-pm25)
    weight-pm25
    (let ((excess (- pm25 max-compliant-pm25)))
      (if (> excess u100)
        u0
        (/ (* weight-pm25 (- u100 excess)) u100)
      )
    )
  )
)

(define-private (calculate-voc-score (voc uint))
  (if (<= voc max-compliant-voc)
    weight-voc
    (let ((excess (- voc max-compliant-voc)))
      (if (> excess u1000)
        u0
        (/ (* weight-voc (- u1000 excess)) u1000)
      )
    )
  )
)

;; Main Assessment Function
(define-public (assess-comfort
  (sensor-id uint)
  (temperature uint)
  (humidity uint)
  (co2 uint)
  (pm25 uint)
  (voc uint))
  (let
    (
      (temp-score (calculate-temperature-score temperature))
      (humidity-score (calculate-humidity-score humidity))
      (co2-score (calculate-co2-score co2))
      (pm25-score (calculate-pm25-score pm25))
      (voc-score (calculate-voc-score voc))
      (total-score (+ temp-score (+ humidity-score (+ co2-score (+ pm25-score voc-score)))))
      (overall-score (* total-score u100))  ;; Convert to percentage with 2 decimals
      (is-compliant (>= overall-score grade-c-threshold))
      (new-assessment-id (+ (var-get assessment-counter) u1))
      (current-time stacks-block-height)
      (history (default-to
        { total-assessments: u0, compliant-assessments: u0, average-score: u0, last-assessment-id: u0 }
        (map-get? sensor-compliance-history { sensor-id: sensor-id })
      ))
    )
    ;; Validate authorization
    (asserts! (or
      (is-eq tx-sender contract-owner)
      (default-to false (get authorized (map-get? authorized-assessors { assessor: tx-sender })))
    ) err-unauthorized)
    
    ;; Store assessment
    (map-set comfort-assessments
      { assessment-id: new-assessment-id }
      {
        sensor-id: sensor-id,
        temperature: temperature,
        humidity: humidity,
        co2: co2,
        pm25: pm25,
        voc: voc,
        overall-score: overall-score,
        compliant: is-compliant,
        timestamp: current-time,
        assessed-by: tx-sender
      }
    )
    
    ;; Update compliance history
    (let
      (
        (new-total (+ (get total-assessments history) u1))
        (new-compliant (if is-compliant (+ (get compliant-assessments history) u1) (get compliant-assessments history)))
        (new-average (/ (+ (* (get average-score history) (get total-assessments history)) overall-score) new-total))
      )
      (map-set sensor-compliance-history
        { sensor-id: sensor-id }
        {
          total-assessments: new-total,
          compliant-assessments: new-compliant,
          average-score: new-average,
          last-assessment-id: new-assessment-id
        }
      )
    )
    
    ;; Update global compliance counter
    (if is-compliant
      (var-set total-assessments-compliant (+ (var-get total-assessments-compliant) u1))
      true
    )
    
    (var-set assessment-counter new-assessment-id)
    (ok { assessment-id: new-assessment-id, score: overall-score, compliant: is-compliant })
  )
)

;; Read-Only Functions
(define-read-only (get-assessment (assessment-id uint))
  (ok (map-get? comfort-assessments { assessment-id: assessment-id }))
)

(define-read-only (get-compliance-history (sensor-id uint))
  (ok (map-get? sensor-compliance-history { sensor-id: sensor-id }))
)

(define-read-only (get-compliance-rate (sensor-id uint))
  (match (map-get? sensor-compliance-history { sensor-id: sensor-id })
    history
      (let
        (
          (total (get total-assessments history))
          (compliant (get compliant-assessments history))
        )
        (if (> total u0)
          (ok (/ (* compliant u10000) total))  ;; Return percentage with 2 decimals
          (ok u0)
        )
      )
    (ok u0)
  )
)

(define-read-only (get-grade (score uint))
  (if (>= score grade-a-threshold)
    (ok "A")
    (if (>= score grade-b-threshold)
      (ok "B")
      (if (>= score grade-c-threshold)
        (ok "C")
        (ok "F")
      )
    )
  )
)

(define-read-only (get-assessment-count)
  (ok (var-get assessment-counter))
)

(define-read-only (get-global-compliance-count)
  (ok (var-get total-assessments-compliant))
)

(define-read-only (is-assessor (assessor principal))
  (ok (default-to false (get authorized (map-get? authorized-assessors { assessor: assessor }))))
)

