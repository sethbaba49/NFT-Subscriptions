(define-non-fungible-token subscription-nft uint)

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-subscription-expired (err u102))
(define-constant err-invalid-duration (err u103))
(define-constant err-token-not-found (err u104))
(define-constant err-insufficient-payment (err u105))
(define-constant err-service-not-found (err u106))
(define-constant err-service-already-exists (err u107))

(define-data-var token-id-nonce uint u1)

(define-map services
  { service-id: uint }
  {
    name: (string-ascii 50),
    monthly-price: uint,
    yearly-price: uint,
    active: bool
  }
)

(define-map subscriptions
  { token-id: uint }
  {
    service-id: uint,
    subscriber: principal,
    start-block: uint,
    end-block: uint,
    subscription-type: (string-ascii 10)
  }
)

(define-map service-id-nonce uint uint)

(define-read-only (get-last-token-id)
  (ok (var-get token-id-nonce))
)

(define-read-only (get-token-uri (token-id uint))
  (ok none)
)

(define-read-only (get-owner (token-id uint))
  (ok (nft-get-owner? subscription-nft token-id))
)

(define-read-only (get-service (service-id uint))
  (map-get? services { service-id: service-id })
)

(define-read-only (get-subscription (token-id uint))
  (map-get? subscriptions { token-id: token-id })
)

(define-read-only (is-subscription-active (token-id uint))
  (match (map-get? subscriptions { token-id: token-id })
    subscription
    (ok (>= (get end-block subscription) stacks-block-height))
    (err err-token-not-found)
  )
)

(define-read-only (get-subscription-remaining-blocks (token-id uint))
  (match (map-get? subscriptions { token-id: token-id })
    subscription
    (if (>= (get end-block subscription) stacks-block-height)
      (ok (- (get end-block subscription) stacks-block-height))
      (ok u0)
    )
    (err err-token-not-found)
  )
)

(define-read-only (can-access-service (token-id uint) (service-id uint))
  (match (map-get? subscriptions { token-id: token-id })
    subscription
    (if (and 
          (is-eq (get service-id subscription) service-id)
          (>= (get end-block subscription) stacks-block-height))
      (ok true)
      (ok false)
    )
    (err err-token-not-found)
  )
)

(define-public (create-service (name (string-ascii 50)) (monthly-price uint) (yearly-price uint))
  (let
    (
      (service-id (default-to u1 (map-get? service-id-nonce u0)))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? services { service-id: service-id })) err-service-already-exists)
    (map-set services
      { service-id: service-id }
      {
        name: name,
        monthly-price: monthly-price,
        yearly-price: yearly-price,
        active: true
      }
    )
    (map-set service-id-nonce u0 (+ service-id u1))
    (ok service-id)
  )
)

(define-public (update-service (service-id uint) (name (string-ascii 50)) (monthly-price uint) (yearly-price uint) (active bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-some (map-get? services { service-id: service-id })) err-service-not-found)
    (map-set services
      { service-id: service-id }
      {
        name: name,
        monthly-price: monthly-price,
        yearly-price: yearly-price,
        active: active
      }
    )
    (ok true)
  )
)

(define-public (mint-monthly-subscription (service-id uint))
  (let
    (
      (token-id (var-get token-id-nonce))
      (service (unwrap! (map-get? services { service-id: service-id }) err-service-not-found))
      (monthly-blocks u4320)
    )
    (asserts! (get active service) err-service-not-found)
    (asserts! (>= (stx-get-balance tx-sender) (get monthly-price service)) err-insufficient-payment)
    (try! (stx-transfer? (get monthly-price service) tx-sender contract-owner))
    (try! (nft-mint? subscription-nft token-id tx-sender))
    (map-set subscriptions
      { token-id: token-id }
      {
        service-id: service-id,
        subscriber: tx-sender,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height monthly-blocks),
        subscription-type: "monthly"
      }
    )
    (var-set token-id-nonce (+ token-id u1))
    (ok token-id)
  )
)

(define-public (mint-yearly-subscription (service-id uint))
  (let
    (
      (token-id (var-get token-id-nonce))
      (service (unwrap! (map-get? services { service-id: service-id }) err-service-not-found))
      (yearly-blocks u52560)
    )
    (asserts! (get active service) err-service-not-found)
    (asserts! (>= (stx-get-balance tx-sender) (get yearly-price service)) err-insufficient-payment)
    (try! (stx-transfer? (get yearly-price service) tx-sender contract-owner))
    (try! (nft-mint? subscription-nft token-id tx-sender))
    (map-set subscriptions
      { token-id: token-id }
      {
        service-id: service-id,
        subscriber: tx-sender,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height yearly-blocks),
        subscription-type: "yearly"
      }
    )
    (var-set token-id-nonce (+ token-id u1))
    (ok token-id)
  )
)

(define-public (renew-monthly-subscription (token-id uint))
  (let
    (
      (subscription (unwrap! (map-get? subscriptions { token-id: token-id }) err-token-not-found))
      (service (unwrap! (map-get? services { service-id: (get service-id subscription) }) err-service-not-found))
      (monthly-blocks u4320)
      (current-end-block (get end-block subscription))
      (new-end-block (+ (if (> current-end-block stacks-block-height) current-end-block stacks-block-height) monthly-blocks))
    )
    (asserts! (is-eq (some tx-sender) (nft-get-owner? subscription-nft token-id)) err-not-token-owner)
    (asserts! (get active service) err-service-not-found)
    (asserts! (>= (stx-get-balance tx-sender) (get monthly-price service)) err-insufficient-payment)
    (try! (stx-transfer? (get monthly-price service) tx-sender contract-owner))
    (map-set subscriptions
      { token-id: token-id }
      (merge subscription { end-block: new-end-block, subscription-type: "monthly" })
    )
    (ok true)
  )
)

(define-public (renew-yearly-subscription (token-id uint))
  (let
    (
      (subscription (unwrap! (map-get? subscriptions { token-id: token-id }) err-token-not-found))
      (service (unwrap! (map-get? services { service-id: (get service-id subscription) }) err-service-not-found))
      (yearly-blocks u52560)
      (current-end-block (get end-block subscription))
      (new-end-block (+ (if (> current-end-block stacks-block-height) current-end-block stacks-block-height) yearly-blocks))
    )
    (asserts! (is-eq (some tx-sender) (nft-get-owner? subscription-nft token-id)) err-not-token-owner)
    (asserts! (get active service) err-service-not-found)
    (asserts! (>= (stx-get-balance tx-sender) (get yearly-price service)) err-insufficient-payment)
    (try! (stx-transfer? (get yearly-price service) tx-sender contract-owner))
    (map-set subscriptions
      { token-id: token-id }
      (merge subscription { end-block: new-end-block, subscription-type: "yearly" })
    )
    (ok true)
  )
)

(define-public (transfer (token-id uint) (sender principal) (recipient principal))
  (let
    (
      (subscription (unwrap! (map-get? subscriptions { token-id: token-id }) err-token-not-found))
    )
    (asserts! (is-eq tx-sender sender) err-not-token-owner)
    (asserts! (is-eq (some sender) (nft-get-owner? subscription-nft token-id)) err-not-token-owner)
    (map-set subscriptions
      { token-id: token-id }
      (merge subscription { subscriber: recipient })
    )
    (try! (nft-transfer? subscription-nft token-id sender recipient))
    (ok true)
  )
)

(define-public (burn (token-id uint))
  (let
    (
      (owner (unwrap! (nft-get-owner? subscription-nft token-id) err-token-not-found))
    )
    (asserts! (is-eq tx-sender owner) err-not-token-owner)
    (map-delete subscriptions { token-id: token-id })
    (nft-burn? subscription-nft token-id owner)
  )
)
