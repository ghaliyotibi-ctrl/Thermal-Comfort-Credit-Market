;; title: iaq-oracle
;; version: 1.0.0
;; summary: Indoor Air Quality Oracle for environmental data collection
;; description: Manages temperature, humidity, CO2, PM2.5, VOC streams with calibration tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-unauthorized (err u101))
(define-constant err-invalid-reading (err u102))
(define-constant err-sensor-not-found (err u103))
(define-constant err-calibration-expired (err u104))
(define-constant err-future-timestamp (err u105))
(define-constant err-stale-data (err u106))

;; Validation ranges (multiplied by 100 for precision)
(define-constant min-temperature u1500)  ;; 15.0C
(define-constant max-temperature u3500)  ;; 35.0C
(define-constant min-humidity u1000)     ;; 10%
(define-constant max-humidity u9500)     ;; 95%
(define-constant max-co2 u5000)          ;; 5000 ppm
(define-constant max-pm25 u500)          ;; 500 ug/m3
(define-constant max-voc u10000)         ;; 10000 ppb
(define-constant calibration-validity-period u7776000) ;; 90 days in seconds
(define-constant max-data-age u3600)     ;; 1 hour in seconds

;; Data Variables
(define-data-var reading-counter uint u0)
(define-data-var sensor-counter uint u0)

;; Data Maps
(define-map sensors
  { sensor-id: uint }
  {
    owner: principal,
    location: (string-ascii 100),
    active: bool,
    last-calibration: uint,
    created-at: uint
  }
)

(define-map environmental-readings
  { reading-id: uint }
  {
    sensor-id: uint,
    temperature: uint,
    humidity: uint,
    co2: uint,
    pm25: uint,
    voc: uint,
    timestamp: uint,
    block-height: uint
  }
)

(define-map sensor-latest-reading
  { sensor-id: uint }
  { reading-id: uint }
)

(define-map authorized-operators
  { operator: principal }
  { authorized: bool }
)

;; Authorization Functions
(define-public (add-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-operators { operator: operator } { authorized: true }))
  )
)

(define-public (remove-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-operators { operator: operator } { authorized: false }))
  )
)

;; Sensor Management
(define-public (register-sensor (location (string-ascii 100)))
  (let
    (
      (new-sensor-id (+ (var-get sensor-counter) u1))
      (current-time stacks-block-height)
    )
    (map-set sensors
      { sensor-id: new-sensor-id }
      {
        owner: tx-sender,
        location: location,
        active: true,
        last-calibration: current-time,
        created-at: current-time
      }
    )
    (var-set sensor-counter new-sensor-id)
    (ok new-sensor-id)
  )
)

(define-public (update-calibration (sensor-id uint))
  (let
    (
      (sensor (unwrap! (map-get? sensors { sensor-id: sensor-id }) err-sensor-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (is-eq tx-sender (get owner sensor)) err-unauthorized)
    (ok (map-set sensors
      { sensor-id: sensor-id }
      (merge sensor { last-calibration: current-time })
    ))
  )
)

(define-public (deactivate-sensor (sensor-id uint))
  (let
    (
      (sensor (unwrap! (map-get? sensors { sensor-id: sensor-id }) err-sensor-not-found))
    )
    (asserts! (is-eq tx-sender (get owner sensor)) err-unauthorized)
    (ok (map-set sensors
      { sensor-id: sensor-id }
      (merge sensor { active: false })
    ))
  )
)

;; Data Submission
(define-public (submit-reading
  (sensor-id uint)
  (temperature uint)
  (humidity uint)
  (co2 uint)
  (pm25 uint)
  (voc uint)
  (timestamp uint))
  (let
    (
      (sensor (unwrap! (map-get? sensors { sensor-id: sensor-id }) err-sensor-not-found))
      (current-time stacks-block-height)
      (new-reading-id (+ (var-get reading-counter) u1))
    )
    ;; Validate authorization
    (asserts! (or
      (is-eq tx-sender (get owner sensor))
      (default-to false (get authorized (map-get? authorized-operators { operator: tx-sender })))
    ) err-unauthorized)
    
    ;; Validate sensor is active
    (asserts! (get active sensor) err-unauthorized)
    
    ;; Validate calibration
    (asserts! (<= (- current-time (get last-calibration sensor)) calibration-validity-period) err-calibration-expired)
    
    ;; Validate timestamp
    (asserts! (<= timestamp current-time) err-future-timestamp)
    (asserts! (<= (- current-time timestamp) max-data-age) err-stale-data)
    
    ;; Validate readings
    (asserts! (and (>= temperature min-temperature) (<= temperature max-temperature)) err-invalid-reading)
    (asserts! (and (>= humidity min-humidity) (<= humidity max-humidity)) err-invalid-reading)
    (asserts! (<= co2 max-co2) err-invalid-reading)
    (asserts! (<= pm25 max-pm25) err-invalid-reading)
    (asserts! (<= voc max-voc) err-invalid-reading)
    
    ;; Store reading
    (map-set environmental-readings
      { reading-id: new-reading-id }
      {
        sensor-id: sensor-id,
        temperature: temperature,
        humidity: humidity,
        co2: co2,
        pm25: pm25,
        voc: voc,
        timestamp: timestamp,
        block-height: stacks-block-height
      }
    )
    
    ;; Update latest reading reference
    (map-set sensor-latest-reading
      { sensor-id: sensor-id }
      { reading-id: new-reading-id }
    )
    
    (var-set reading-counter new-reading-id)
    (ok new-reading-id)
  )
)

;; Read-Only Functions
(define-read-only (get-sensor (sensor-id uint))
  (ok (map-get? sensors { sensor-id: sensor-id }))
)

(define-read-only (get-reading (reading-id uint))
  (ok (map-get? environmental-readings { reading-id: reading-id }))
)

(define-read-only (get-latest-reading (sensor-id uint))
  (match (map-get? sensor-latest-reading { sensor-id: sensor-id })
    latest-ref (ok (map-get? environmental-readings { reading-id: (get reading-id latest-ref) }))
    (ok none)
  )
)

(define-read-only (is-calibration-valid (sensor-id uint))
  (match (map-get? sensors { sensor-id: sensor-id })
    sensor
      (let
        (
          (current-time stacks-block-height)
          (time-since-calibration (- current-time (get last-calibration sensor)))
        )
        (ok (<= time-since-calibration calibration-validity-period))
      )
    err-sensor-not-found
  )
)

(define-read-only (get-reading-count)
  (ok (var-get reading-counter))
)

(define-read-only (get-sensor-count)
  (ok (var-get sensor-counter))
)

(define-read-only (is-operator (operator principal))
  (ok (default-to false (get authorized (map-get? authorized-operators { operator: operator }))))
)

