;; VortexAMM - Decentralized Exchange Protocol
;; Constant-product AMM on Stacks with Bitcoin finality

;; Constants
(define-constant amm-owner tx-sender)
(define-constant err-unauthorized (err u300))
(define-constant err-paused (err u301))
(define-constant err-insufficient-liquidity (err u302))
(define-constant err-invalid-value (err u303))
(define-constant err-slippage-exceeded (err u304))
(define-constant err-zero-amount (err u305))
(define-constant err-lane-exists (err u306))
(define-constant err-lane-not-found (err u307))
(define-constant err-insufficient-balance (err u308))

(define-constant precision-base u1000)
(define-constant exchange-fee u3) ;; 0.3% fee per swap

;; State Variables
(define-data-var lane-index uint u0)

;; Storage Maps
(define-map vortex-lanes
  { lane-id: uint }
  {
    coin-one: principal,
    coin-two: principal,
    weight-one: uint,
    weight-two: uint,
    vrtx-supply: uint
  }
)

(define-map vrtx-balances
  { lane-id: uint, participant: principal }
  { vrtx-amount: uint }
)

(define-map lane-directory
  { operator: principal, coin-one: principal, coin-two: principal }
  { lane-id: uint }
)

;; Read-only Functions

(define-read-only (get-lane (lane-id uint))
  (map-get? vortex-lanes { lane-id: lane-id })
)

(define-read-only (get-vrtx-balance (lane-id uint) (participant principal))
  (default-to
    { vrtx-amount: u0 }
    (map-get? vrtx-balances { lane-id: lane-id, participant: participant })
  )
)

(define-read-only (find-lane (coin-one principal) (coin-two principal))
  (map-get? lane-directory { operator: amm-owner, coin-one: coin-one, coin-two: coin-two })
)

(define-read-only (get-output-amount (amount-in uint) (weight-in uint) (weight-out uint))
  (let
    (
      (amount-in-with-fee (- (* amount-in (- precision-base exchange-fee)) u0))
      (numerator (* amount-in-with-fee weight-out))
      (denominator (+ (* weight-in precision-base) amount-in-with-fee))
    )
    (ok (/ numerator denominator))
  )
)

(define-read-only (estimate-swap (lane-id uint) (coin-in principal) (amount-in uint))
  (let
    (
      (lane (unwrap! (get-lane lane-id) err-lane-not-found))
      (coin-one (get coin-one lane))
      (coin-two (get coin-two lane))
      (weight-one (get weight-one lane))
      (weight-two (get weight-two lane))
    )
    (if (is-eq coin-in coin-one)
      (get-output-amount amount-in weight-one weight-two)
      (if (is-eq coin-in coin-two)
        (get-output-amount amount-in weight-two weight-one)
        err-lane-not-found
      )
    )
  )
)

;; Helper Functions

(define-private (min-of (x uint) (y uint))
  (if (< x y) x y)
)

;; Public Functions

(define-public (open-lane (coin-one principal) (coin-two principal) (seed-one uint) (seed-two uint))
  (let
    (
      (lane-id (var-get lane-index))
      (initial-vrtx (sqrti (* seed-one seed-two)))
    )
    (asserts! (> seed-one u0) err-zero-amount)
    (asserts! (> seed-two u0) err-zero-amount)
    (asserts! (is-none (find-lane coin-one coin-two)) err-lane-exists)

    ;; Store lane state
    (map-set vortex-lanes
      { lane-id: lane-id }
      {
        coin-one: coin-one,
        coin-two: coin-two,
        weight-one: seed-one,
        weight-two: seed-two,
        vrtx-supply: initial-vrtx
      }
    )

    ;; Register lane
    (map-set lane-directory
      { operator: amm-owner, coin-one: coin-one, coin-two: coin-two }
      { lane-id: lane-id }
    )

    ;; Credit initial vrtx tokens
    (map-set vrtx-balances
      { lane-id: lane-id, participant: tx-sender }
      { vrtx-amount: initial-vrtx }
    )

    ;; Advance index
    (var-set lane-index (+ lane-id u1))

    (ok lane-id)
  )
)

(define-public (join-lane (lane-id uint) (amount-one uint) (amount-two uint) (min-vrtx uint))
  (let
    (
      (lane (unwrap! (get-lane lane-id) err-lane-not-found))
      (weight-one (get weight-one lane))
      (weight-two (get weight-two lane))
      (vrtx-supply (get vrtx-supply lane))
      (vrtx-minted (min-of
        (/ (* amount-one vrtx-supply) weight-one)
        (/ (* amount-two vrtx-supply) weight-two)
      ))
      (current-vrtx (get vrtx-amount (get-vrtx-balance lane-id tx-sender)))
    )
    (asserts! (> amount-one u0) err-zero-amount)
    (asserts! (> amount-two u0) err-zero-amount)
    (asserts! (>= vrtx-minted min-vrtx) err-slippage-exceeded)

    ;; Update weights
    (map-set vortex-lanes
      { lane-id: lane-id }
      (merge lane {
        weight-one: (+ weight-one amount-one),
        weight-two: (+ weight-two amount-two),
        vrtx-supply: (+ vrtx-supply vrtx-minted)
      })
    )

    ;; Update vrtx balance
    (map-set vrtx-balances
      { lane-id: lane-id, participant: tx-sender }
      { vrtx-amount: (+ current-vrtx vrtx-minted) }
    )

    (ok vrtx-minted)
  )
)

(define-public (exit-lane (lane-id uint) (vrtx-burned uint) (min-one uint) (min-two uint))
  (let
    (
      (lane (unwrap! (get-lane lane-id) err-lane-not-found))
      (weight-one (get weight-one lane))
      (weight-two (get weight-two lane))
      (vrtx-supply (get vrtx-supply lane))
      (current-vrtx (get vrtx-amount (get-vrtx-balance lane-id tx-sender)))
      (out-one (/ (* vrtx-burned weight-one) vrtx-supply))
      (out-two (/ (* vrtx-burned weight-two) vrtx-supply))
    )
    (asserts! (> vrtx-burned u0) err-zero-amount)
    (asserts! (>= current-vrtx vrtx-burned) err-insufficient-balance)
    (asserts! (>= out-one min-one) err-slippage-exceeded)
    (asserts! (>= out-two min-two) err-slippage-exceeded)

    ;; Update weights
    (map-set vortex-lanes
      { lane-id: lane-id }
      (merge lane {
        weight-one: (- weight-one out-one),
        weight-two: (- weight-two out-two),
        vrtx-supply: (- vrtx-supply vrtx-burned)
      })
    )

    ;; Update vrtx balance
    (map-set vrtx-balances
      { lane-id: lane-id, participant: tx-sender }
      { vrtx-amount: (- current-vrtx vrtx-burned) }
    )

    (ok { out-one: out-one, out-two: out-two })
  )
)

(define-public (swap-one-for-two (lane-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (lane (unwrap! (get-lane lane-id) err-lane-not-found))
      (weight-one (get weight-one lane))
      (weight-two (get weight-two lane))
      (amount-out (unwrap! (get-output-amount amount-in weight-one weight-two) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update weights
    (map-set vortex-lanes
      { lane-id: lane-id }
      (merge lane {
        weight-one: (+ weight-one amount-in),
        weight-two: (- weight-two amount-out)
      })
    )

    (ok amount-out)
  )
)

(define-public (swap-two-for-one (lane-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (lane (unwrap! (get-lane lane-id) err-lane-not-found))
      (weight-one (get weight-one lane))
      (weight-two (get weight-two lane))
      (amount-out (unwrap! (get-output-amount amount-in weight-two weight-one) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update weights
    (map-set vortex-lanes
      { lane-id: lane-id }
      (merge lane {
        weight-one: (- weight-one amount-out),
        weight-two: (+ weight-two amount-in)
      })
    )

    (ok amount-out)
  )
)