;; ProofShip - Blockchain Shipment Proofs
;; A smart contract for timestamped delivery event proofs

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-not-authorized (err u100))
(define-constant err-shipment-not-found (err u101))
(define-constant err-shipment-exists (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-already-delivered (err u104))
(define-constant err-not-recipient (err u105))
(define-constant err-not-carrier (err u106))
(define-constant err-already-disputed (err u107))
(define-constant err-not-disputed (err u108))
(define-constant err-event-not-found (err u109))
(define-constant err-invalid-event (err u110))

;; Shipment status codes
(define-constant status-registered u0)
(define-constant status-picked-up u1)
(define-constant status-in-transit u2)
(define-constant status-out-for-delivery u3)
(define-constant status-delivered u4)
(define-constant status-failed u5)
(define-constant status-returned u6)

;; Event types
(define-constant event-created u0)
(define-constant event-picked-up u1)
(define-constant event-checkpoint u2)
(define-constant event-delivered u3)
(define-constant event-failed u4)
(define-constant event-returned u5)

;; Data Variables
(define-data-var shipment-nonce uint u0)
(define-data-var event-nonce uint u0)

;; Data Maps
(define-map shipments
  { shipment-id: uint }
  {
    sender: principal,
    recipient: principal,
    carrier: principal,
    tracking-number: (string-ascii 64),
    status: uint,
    created-at: uint,
    delivered-at: (optional uint),
    confirmed-by-recipient: bool,
    disputed: bool,
    dispute-resolved: bool,
    total-events: uint,
    description: (string-utf8 256)
  }
)

(define-map shipment-events
  { shipment-id: uint, event-id: uint }
  {
    event-type: uint,
    timestamp: uint,
    block-height: uint,
    location: (string-utf8 128),
    notes: (string-utf8 256),
    recorded-by: principal
  }
)

(define-map shipment-metadata
  { shipment-id: uint, key: (string-ascii 32) }
  {
    value: (string-utf8 256),
    added-at: uint,
    added-by: principal
  }
)

(define-map authorized-carriers
  { carrier: principal }
  { authorized: bool, registered-at: uint }
)

(define-map sender-shipment-count
  { sender: principal }
  { count: uint }
)

(define-map recipient-shipment-count
  { recipient: principal }
  { count: uint }
)

;; Private Functions
(define-private (is-valid-status (status uint))
  (or
    (is-eq status status-registered)
    (is-eq status status-picked-up)
    (is-eq status status-in-transit)
    (is-eq status status-out-for-delivery)
    (is-eq status status-delivered)
    (is-eq status status-failed)
    (is-eq status status-returned)
  )
)

(define-private (is-valid-event-type (event-type uint))
  (or
    (is-eq event-type event-created)
    (is-eq event-type event-picked-up)
    (is-eq event-type event-checkpoint)
    (is-eq event-type event-delivered)
    (is-eq event-type event-failed)
    (is-eq event-type event-returned)
  )
)

(define-private (increment-sender-count (sender principal))
  (let
    (
      (current-count (default-to { count: u0 } (map-get? sender-shipment-count { sender: sender })))
    )
    (map-set sender-shipment-count
      { sender: sender }
      { count: (+ (get count current-count) u1) }
    )
  )
)

(define-private (increment-recipient-count (recipient principal))
  (let
    (
      (current-count (default-to { count: u0 } (map-get? recipient-shipment-count { recipient: recipient })))
    )
    (map-set recipient-shipment-count
      { recipient: recipient }
      { count: (+ (get count current-count) u1) }
    )
  )
)

;; Public Functions
(define-public (register-carrier (carrier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-not-authorized)
    (ok (map-set authorized-carriers
      { carrier: carrier }
      { authorized: true, registered-at: stacks-block-height }
    ))
  )
)

(define-public (revoke-carrier (carrier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-not-authorized)
    (ok (map-set authorized-carriers
      { carrier: carrier }
      { authorized: false, registered-at: stacks-block-height }
    ))
  )
)

(define-public (register-shipment
  (recipient principal)
  (carrier principal)
  (tracking-number (string-ascii 64))
  (description (string-utf8 256))
)
  (let
    (
      (new-shipment-id (+ (var-get shipment-nonce) u1))
      (carrier-data (map-get? authorized-carriers { carrier: carrier }))
    )
    (asserts! (is-some carrier-data) err-not-carrier)
    (asserts! (get authorized (unwrap-panic carrier-data)) err-not-carrier)
    
    (map-set shipments
      { shipment-id: new-shipment-id }
      {
        sender: tx-sender,
        recipient: recipient,
        carrier: carrier,
        tracking-number: tracking-number,
        status: status-registered,
        created-at: stacks-block-height,
        delivered-at: none,
        confirmed-by-recipient: false,
        disputed: false,
        dispute-resolved: false,
        total-events: u0,
        description: description
      }
    )
    
    (increment-sender-count tx-sender)
    (increment-recipient-count recipient)
    (var-set shipment-nonce new-shipment-id)
    
    (ok new-shipment-id)
  )
)

(define-public (add-event
  (shipment-id uint)
  (event-type uint)
  (location (string-utf8 128))
  (notes (string-utf8 256))
)
  (let
    (
      (shipment (unwrap! (map-get? shipments { shipment-id: shipment-id }) err-shipment-not-found))
      (carrier-data (map-get? authorized-carriers { carrier: tx-sender }))
      (current-event-count (get total-events shipment))
      (new-event-id (+ current-event-count u1))
    )
    (asserts! (is-valid-event-type event-type) err-invalid-event)
    (asserts! (or
      (is-eq tx-sender (get carrier shipment))
      (and (is-some carrier-data) (get authorized (unwrap-panic carrier-data)))
    ) err-not-carrier)
    (asserts! (not (is-eq (get status shipment) status-delivered)) err-already-delivered)
    
    (map-set shipment-events
      { shipment-id: shipment-id, event-id: new-event-id }
      {
        event-type: event-type,
        timestamp: stacks-block-height,
        block-height: stacks-block-height,
        location: location,
        notes: notes,
        recorded-by: tx-sender
      }
    )
    
    (map-set shipments
      { shipment-id: shipment-id }
      (merge shipment { total-events: new-event-id })
    )
    
    (ok new-event-id)
  )
)

(define-public (update-status
  (shipment-id uint)
  (new-status uint)
)
  (let
    (
      (shipment (unwrap! (map-get? shipments { shipment-id: shipment-id }) err-shipment-not-found))
      (carrier-data (map-get? authorized-carriers { carrier: tx-sender }))
    )
    (asserts! (is-valid-status new-status) err-invalid-status)
    (asserts! (or
      (is-eq tx-sender (get carrier shipment))
      (and (is-some carrier-data) (get authorized (unwrap-panic carrier-data)))
    ) err-not-carrier)
    (asserts! (not (is-eq (get status shipment) status-delivered)) err-already-delivered)
    
    (if (is-eq new-status status-delivered)
      (ok (map-set shipments
        { shipment-id: shipment-id }
        (merge shipment {
          status: new-status,
          delivered-at: (some stacks-block-height)
        })
      ))
      (ok (map-set shipments
        { shipment-id: shipment-id }
        (merge shipment { status: new-status })
      ))
    )
  )
)

(define-public (confirm-delivery (shipment-id uint))
  (let
    (
      (shipment (unwrap! (map-get? shipments { shipment-id: shipment-id }) err-shipment-not-found))
    )
    (asserts! (is-eq tx-sender (get recipient shipment)) err-not-recipient)
    (asserts! (is-eq (get status shipment) status-delivered) err-invalid-status)
    
    (ok (map-set shipments
      { shipment-id: shipment-id }
      (merge shipment { confirmed-by-recipient: true })
    ))
  )
)

(define-public (dispute-shipment
  (shipment-id uint)
  (reason (string-utf8 256))
)
  (let
    (
      (shipment (unwrap! (map-get? shipments { shipment-id: shipment-id }) err-shipment-not-found))
    )
    (asserts! (or
      (is-eq tx-sender (get sender shipment))
      (is-eq tx-sender (get recipient shipment))
    ) err-not-authorized)
    (asserts! (not (get disputed shipment)) err-already-disputed)
    
    (map-set shipments
      { shipment-id: shipment-id }
      (merge shipment { disputed: true })
    )
    
    (map-set shipment-metadata
      { shipment-id: shipment-id, key: "dispute-reason" }
      {
        value: reason,
        added-at: stacks-block-height,
        added-by: tx-sender
      }
    )
    
    (ok true)
  )
)

(define-public (resolve-dispute
  (shipment-id uint)
  (resolution (string-utf8 256))
)
  (let
    (
      (shipment (unwrap! (map-get? shipments { shipment-id: shipment-id }) err-shipment-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-not-authorized)
    (asserts! (get disputed shipment) err-not-disputed)
    
    (map-set shipments
      { shipment-id: shipment-id }
      (merge shipment { dispute-resolved: true })
    )
    
    (map-set shipment-metadata
      { shipment-id: shipment-id, key: "dispute-resolution" }
      {
        value: resolution,
        added-at: stacks-block-height,
        added-by: tx-sender
      }
    )
    
    (ok true)
  )
)

(define-public (add-metadata
  (shipment-id uint)
  (key (string-ascii 32))
  (value (string-utf8 256))
)
  (let
    (
      (shipment (unwrap! (map-get? shipments { shipment-id: shipment-id }) err-shipment-not-found))
      (carrier-data (map-get? authorized-carriers { carrier: tx-sender }))
    )
    (asserts! (or
      (is-eq tx-sender (get sender shipment))
      (is-eq tx-sender (get carrier shipment))
      (and (is-some carrier-data) (get authorized (unwrap-panic carrier-data)))
    ) err-not-authorized)
    
    (ok (map-set shipment-metadata
      { shipment-id: shipment-id, key: key }
      {
        value: value,
        added-at: stacks-block-height,
        added-by: tx-sender
      }
    ))
  )
)

(define-public (transfer-carrier
  (shipment-id uint)
  (new-carrier principal)
)
  (let
    (
      (shipment (unwrap! (map-get? shipments { shipment-id: shipment-id }) err-shipment-not-found))
      (carrier-data (map-get? authorized-carriers { carrier: new-carrier }))
    )
    (asserts! (is-eq tx-sender (get carrier shipment)) err-not-carrier)
    (asserts! (is-some carrier-data) err-not-carrier)
    (asserts! (get authorized (unwrap-panic carrier-data)) err-not-carrier)
    (asserts! (not (is-eq (get status shipment) status-delivered)) err-already-delivered)
    
    (ok (map-set shipments
      { shipment-id: shipment-id }
      (merge shipment { carrier: new-carrier })
    ))
  )
)

;; Read-Only Functions
(define-read-only (get-shipment (shipment-id uint))
  (ok (map-get? shipments { shipment-id: shipment-id }))
)

(define-read-only (get-event (shipment-id uint) (event-id uint))
  (ok (map-get? shipment-events { shipment-id: shipment-id, event-id: event-id }))
)

(define-read-only (get-shipment-events (shipment-id uint))
  (let
    (
      (shipment (unwrap! (map-get? shipments { shipment-id: shipment-id }) err-shipment-not-found))
    )
    (ok (get total-events shipment))
  )
)

(define-read-only (get-metadata (shipment-id uint) (key (string-ascii 32)))
  (ok (map-get? shipment-metadata { shipment-id: shipment-id, key: key }))
)

(define-read-only (is-carrier (address principal))
  (let
    (
      (carrier-data (map-get? authorized-carriers { carrier: address }))
    )
    (ok (and (is-some carrier-data) (get authorized (unwrap-panic carrier-data))))
  )
)

(define-read-only (get-shipment-count (sender principal))
  (ok (default-to { count: u0 } (map-get? sender-shipment-count { sender: sender })))
)

(define-read-only (get-recipient-shipment-count (recipient principal))
  (ok (default-to { count: u0 } (map-get? recipient-shipment-count { recipient: recipient })))
)

(define-read-only (get-current-nonce)
  (ok (var-get shipment-nonce))
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; title: proofship
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

