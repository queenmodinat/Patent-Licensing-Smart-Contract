;; Patent Licensing Agreement Smart Contract
;; Manages patent registration, licensing, royalty payments, and disputes

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-expired (err u105))
(define-constant err-not-active (err u106))
(define-constant err-insufficient-funds (err u107))
(define-constant err-invalid-status (err u108))
(define-constant err-invalid-input (err u109))

;; Data Variables
(define-data-var patent-nonce uint u0)
(define-data-var license-nonce uint u0)
(define-data-var platform-fee-percentage uint u5)

;; Data Maps
(define-map patents
  uint
  {
    owner: principal,
    patent-hash: (buff 32),
    title: (string-ascii 100),
    description: (string-ascii 500),
    registration-date: uint,
    expiry-date: uint,
    is-active: bool,
    base-royalty-rate: uint
  }
)

(define-map licenses
  uint
  {
    patent-id: uint,
    licensee: principal,
    licensor: principal,
    start-date: uint,
    end-date: uint,
    royalty-rate: uint,
    total-paid: uint,
    is-active: bool,
    exclusive: bool
  }
)

(define-map patent-earnings
  {patent-id: uint, owner: principal}
  uint
)

(define-map license-payments
  {license-id: uint, payment-id: uint}
  {
    amount: uint,
    timestamp: uint,
    period: (string-ascii 20)
  }
)

(define-map payment-counter
  uint
  uint
)

(define-map patent-disputes
  uint
  {
    patent-id: uint,
    complainant: principal,
    reason: (string-ascii 300),
    status: (string-ascii 20),
    filed-at: uint
  }
)

;; Private validation functions
(define-private (is-valid-string (str (string-ascii 100)))
  (> (len str) u0)
)

(define-private (is-valid-long-string (str (string-ascii 500)))
  (> (len str) u0)
)

(define-private (is-valid-description (str (string-ascii 300)))
  (> (len str) u0)
)

(define-private (is-valid-period (str (string-ascii 20)))
  (> (len str) u0)
)

(define-private (is-valid-buffer (buf (buff 32)))
  (is-eq (len buf) u32)
)

;; Read-only functions
(define-read-only (get-patent (patent-id uint))
  (map-get? patents patent-id)
)

(define-read-only (get-license (license-id uint))
  (map-get? licenses license-id)
)

(define-read-only (get-patent-earnings (patent-id uint) (owner principal))
  (default-to u0 (map-get? patent-earnings {patent-id: patent-id, owner: owner}))
)

(define-read-only (get-platform-fee)
  (var-get platform-fee-percentage)
)

(define-read-only (calculate-royalty (amount uint) (rate uint))
  (/ (* amount rate) u10000)
)

(define-read-only (is-license-valid (license-id uint))
  (match (get-license license-id)
    license-data
      (and 
        (get is-active license-data)
        (<= block-height (get end-date license-data))
      )
    false
  )
)

(define-read-only (get-payment-count (license-id uint))
  (default-to u0 (map-get? payment-counter license-id))
)

(define-read-only (get-dispute (dispute-id uint))
  (map-get? patent-disputes dispute-id)
)

;; Public functions
(define-public (register-patent 
  (patent-hash (buff 32))
  (title (string-ascii 100))
  (description (string-ascii 500))
  (validity-period uint)
  (base-royalty-rate uint)
)
  (let
    (
      (new-patent-id (+ (var-get patent-nonce) u1))
      (expiry (+ block-height validity-period))
      (validated-hash patent-hash)
      (validated-title title)
      (validated-desc description)
    )
    (asserts! (is-valid-buffer validated-hash) err-invalid-input)
    (asserts! (is-valid-string validated-title) err-invalid-input)
    (asserts! (is-valid-long-string validated-desc) err-invalid-input)
    (asserts! (> validity-period u0) err-invalid-amount)
    (asserts! (<= base-royalty-rate u10000) err-invalid-amount)
    
    (map-set patents new-patent-id {
      owner: tx-sender,
      patent-hash: validated-hash,
      title: validated-title,
      description: validated-desc,
      registration-date: block-height,
      expiry-date: expiry,
      is-active: true,
      base-royalty-rate: base-royalty-rate
    })
    
    (var-set patent-nonce new-patent-id)
    (ok new-patent-id)
  )
)

(define-public (create-license
  (patent-id uint)
  (licensee principal)
  (duration uint)
  (royalty-rate uint)
  (exclusive bool)
)
  (let
    (
      (patent-data (unwrap! (get-patent patent-id) err-not-found))
      (new-license-id (+ (var-get license-nonce) u1))
      (end-date (+ block-height duration))
      (validated-licensee licensee)
      (validated-exclusive exclusive)
    )
    (asserts! (not (is-eq validated-licensee tx-sender)) err-invalid-input)
    (asserts! (is-eq tx-sender (get owner patent-data)) err-unauthorized)
    (asserts! (get is-active patent-data) err-not-active)
    (asserts! (<= block-height (get expiry-date patent-data)) err-expired)
    (asserts! (> duration u0) err-invalid-amount)
    (asserts! (<= royalty-rate u10000) err-invalid-amount)
    
    (map-set licenses new-license-id {
      patent-id: patent-id,
      licensee: validated-licensee,
      licensor: tx-sender,
      start-date: block-height,
      end-date: end-date,
      royalty-rate: royalty-rate,
      total-paid: u0,
      is-active: true,
      exclusive: validated-exclusive
    })
    
    (map-set payment-counter new-license-id u0)
    (var-set license-nonce new-license-id)
    (ok new-license-id)
  )
)

(define-public (pay-royalty (license-id uint) (amount uint) (period (string-ascii 20)))
  (let
    (
      (license-data (unwrap! (get-license license-id) err-not-found))
      (patent-data (unwrap! (get-patent (get patent-id license-data)) err-not-found))
      (royalty-amount (calculate-royalty amount (get royalty-rate license-data)))
      (platform-fee (/ (* royalty-amount (var-get platform-fee-percentage)) u100))
      (net-royalty (- royalty-amount platform-fee))
      (current-count (default-to u0 (map-get? payment-counter license-id)))
      (validated-period period)
    )
    (asserts! (is-valid-period validated-period) err-invalid-input)
    (asserts! (is-eq tx-sender (get licensee license-data)) err-unauthorized)
    (asserts! (is-license-valid license-id) err-not-active)
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (stx-transfer? royalty-amount tx-sender (get licensor license-data)))
    
    (map-set licenses license-id
      (merge license-data {total-paid: (+ (get total-paid license-data) royalty-amount)})
    )
    
    (map-set patent-earnings
      {patent-id: (get patent-id license-data), owner: (get owner patent-data)}
      (+ (get-patent-earnings (get patent-id license-data) (get owner patent-data)) net-royalty)
    )
    
    (map-set license-payments
      {license-id: license-id, payment-id: (+ current-count u1)}
      {amount: royalty-amount, timestamp: block-height, period: validated-period}
    )
    
    (map-set payment-counter license-id (+ current-count u1))
    (ok true)
  )
)

(define-public (revoke-license (license-id uint))
  (let
    ((license-data (unwrap! (get-license license-id) err-not-found)))
    (asserts! (is-eq tx-sender (get licensor license-data)) err-unauthorized)
    (asserts! (get is-active license-data) err-not-active)
    
    (map-set licenses license-id
      (merge license-data {is-active: false})
    )
    (ok true)
  )
)

(define-public (transfer-patent (patent-id uint) (new-owner principal))
  (let
    ((patent-data (unwrap! (get-patent patent-id) err-not-found)))
    (asserts! (not (is-eq new-owner tx-sender)) err-invalid-input)
    (asserts! (is-eq tx-sender (get owner patent-data)) err-unauthorized)
    (asserts! (get is-active patent-data) err-not-active)
    
    (map-set patents patent-id
      (merge patent-data {owner: new-owner})
    )
    (ok true)
  )
)

(define-public (deactivate-patent (patent-id uint))
  (let
    ((patent-data (unwrap! (get-patent patent-id) err-not-found)))
    (asserts! (is-eq tx-sender (get owner patent-data)) err-unauthorized)
    
    (map-set patents patent-id
      (merge patent-data {is-active: false})
    )
    (ok true)
  )
)

(define-public (file-dispute (patent-id uint) (reason (string-ascii 300)))
  (let
    (
      (patent-data (unwrap! (get-patent patent-id) err-not-found))
      (dispute-id (+ (var-get license-nonce) u1))
      (validated-patent-id patent-id)
      (validated-reason reason)
    )
    (asserts! (is-valid-description validated-reason) err-invalid-input)
    
    (map-set patent-disputes dispute-id {
      patent-id: validated-patent-id,
      complainant: tx-sender,
      reason: validated-reason,
      status: "pending",
      filed-at: block-height
    })
    (ok dispute-id)
  )
)

(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u20) err-invalid-amount)
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

(define-public (extend-license (license-id uint) (additional-blocks uint))
  (let
    ((license-data (unwrap! (get-license license-id) err-not-found)))
    (asserts! (is-eq tx-sender (get licensor license-data)) err-unauthorized)
    (asserts! (get is-active license-data) err-not-active)
    (asserts! (> additional-blocks u0) err-invalid-amount)
    
    (map-set licenses license-id
      (merge license-data {end-date: (+ (get end-date license-data) additional-blocks)})
    )
    (ok true)
  )
)