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

(define-constant err-gift-not-found (err u108))
(define-constant err-gift-already-claimed (err u109))
(define-constant err-cannot-gift-self (err u110))

(define-constant err-subscription-not-active (err u111))
(define-constant err-subscription-already-paused (err u112))
(define-constant err-subscription-not-paused (err u113))

(define-constant err-referral-already-claimed (err u114))
(define-constant err-referral-invalid (err u115))
(define-constant referral-bonus-blocks u720)

(define-constant err-discount-not-found (err u116))
(define-constant err-discount-expired (err u117))
(define-constant err-discount-max-uses-reached (err u118))
(define-constant err-invalid-discount-percentage (err u119))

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


(define-map gift-registry
  { gift-id: uint }
  {
    service-id: uint,
    gifter: principal,
    recipient: principal,
    subscription-type: (string-ascii 10),
    claimed: bool,
    created-block: uint
  }
)

(define-data-var gift-id-nonce uint u1)

(define-read-only (get-gift (gift-id uint))
  (map-get? gift-registry { gift-id: gift-id })
)

(define-read-only (get-pending-gifts (recipient-addr principal))
  (get gifts (fold check-and-add-pending-gift (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20) 
    { gifts: (list), addr: recipient-addr }))
)

(define-read-only (check-and-add-pending-gift (gift-id uint) (state { gifts: (list 20 uint), addr: principal }))
  (match (map-get? gift-registry { gift-id: gift-id })
    gift (if (and (is-eq (get recipient gift) (get addr state)) (not (get claimed gift)))
           { gifts: (unwrap-panic (as-max-len? (append (get gifts state) gift-id) u20)), addr: (get addr state) }
           state)
    state
  )
)

(define-read-only (check-gift-for-recipient (gift-id uint) (recipient principal))
  (match (map-get? gift-registry { gift-id: gift-id })
    gift (and (is-eq (get recipient gift) recipient) (not (get claimed gift)))
    false
  )
)

(define-public (gift-monthly-subscription (service-id uint) (recipient principal))
  (let
    (
      (gift-id (var-get gift-id-nonce))
      (service (unwrap! (map-get? services { service-id: service-id }) err-service-not-found))
    )
    (asserts! (get active service) err-service-not-found)
    (asserts! (not (is-eq tx-sender recipient)) err-cannot-gift-self)
    (asserts! (>= (stx-get-balance tx-sender) (get monthly-price service)) err-insufficient-payment)
    (try! (stx-transfer? (get monthly-price service) tx-sender contract-owner))
    (map-set gift-registry
      { gift-id: gift-id }
      {
        service-id: service-id,
        gifter: tx-sender,
        recipient: recipient,
        subscription-type: "monthly",
        claimed: false,
        created-block: stacks-block-height
      }
    )
    (var-set gift-id-nonce (+ gift-id u1))
    (ok gift-id)
  )
)

(define-public (gift-yearly-subscription (service-id uint) (recipient principal))
  (let
    (
      (gift-id (var-get gift-id-nonce))
      (service (unwrap! (map-get? services { service-id: service-id }) err-service-not-found))
    )
    (asserts! (get active service) err-service-not-found)
    (asserts! (not (is-eq tx-sender recipient)) err-cannot-gift-self)
    (asserts! (>= (stx-get-balance tx-sender) (get yearly-price service)) err-insufficient-payment)
    (try! (stx-transfer? (get yearly-price service) tx-sender contract-owner))
    (map-set gift-registry
      { gift-id: gift-id }
      {
        service-id: service-id,
        gifter: tx-sender,
        recipient: recipient,
        subscription-type: "yearly",
        claimed: false,
        created-block: stacks-block-height
      }
    )
    (var-set gift-id-nonce (+ gift-id u1))
    (ok gift-id)
  )
)

(define-public (claim-gift (gift-id uint))
  (let
    (
      (gift (unwrap! (map-get? gift-registry { gift-id: gift-id }) err-gift-not-found))
      (token-id (var-get token-id-nonce))
      (duration-blocks (if (is-eq (get subscription-type gift) "monthly") u4320 u52560))
    )
    (asserts! (is-eq tx-sender (get recipient gift)) err-not-token-owner)
    (asserts! (not (get claimed gift)) err-gift-already-claimed)
    (try! (nft-mint? subscription-nft token-id tx-sender))
    (map-set subscriptions
      { token-id: token-id }
      {
        service-id: (get service-id gift),
        subscriber: tx-sender,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height duration-blocks),
        subscription-type: (get subscription-type gift)
      }
    )
    (map-set gift-registry
      { gift-id: gift-id }
      (merge gift { claimed: true })
    )
    (var-set token-id-nonce (+ token-id u1))
    (ok token-id)
  )
)

(define-map service-analytics
  { service-id: uint }
  {
    total-subscriptions: uint,
    monthly-subscriptions: uint,
    yearly-subscriptions: uint,
    total-revenue: uint,
    renewals-count: uint
  }
)

(define-map global-analytics uint
  {
    total-services: uint,
    total-active-subscriptions: uint,
    total-revenue: uint,
    most-popular-service: uint
  }
)

(define-read-only (get-service-analytics (service-id uint))
  (default-to 
    { total-subscriptions: u0, monthly-subscriptions: u0, yearly-subscriptions: u0, 
      total-revenue: u0, renewals-count: u0 }
    (map-get? service-analytics { service-id: service-id })
  )
)

(define-read-only (get-global-analytics)
  (default-to 
    { total-services: u0, total-active-subscriptions: u0, total-revenue: u0, most-popular-service: u1 }
    (map-get? global-analytics u0)
  )
)

(define-read-only (get-service-conversion-rate (service-id uint))
  (let
    (
      (analytics (get-service-analytics service-id))
      (total-subs (get total-subscriptions analytics))
      (renewals (get renewals-count analytics))
    )
    (if (> total-subs u0)
      (ok (/ (* renewals u100) total-subs))
      (ok u0)
    )
  )
)

(define-private (update-service-analytics (service-id uint) (subscription-type (string-ascii 10)) (revenue uint) (is-renewal bool))
  (let
    (
      (current-analytics (get-service-analytics service-id))
      (is-monthly (is-eq subscription-type "monthly"))
      (new-analytics {
        total-subscriptions: (+ (get total-subscriptions current-analytics) (if is-renewal u0 u1)),
        monthly-subscriptions: (+ (get monthly-subscriptions current-analytics) (if (and is-monthly (not is-renewal)) u1 u0)),
        yearly-subscriptions: (+ (get yearly-subscriptions current-analytics) (if (and (not is-monthly) (not is-renewal)) u1 u0)),
        total-revenue: (+ (get total-revenue current-analytics) revenue),
        renewals-count: (+ (get renewals-count current-analytics) (if is-renewal u1 u0))
      })
    )
    (map-set service-analytics { service-id: service-id } new-analytics)
    (update-global-analytics service-id new-analytics)
  )
)

(define-private (update-global-analytics (service-id uint) (service-analytics-data { total-subscriptions: uint, monthly-subscriptions: uint, yearly-subscriptions: uint, total-revenue: uint, renewals-count: uint }))
  (let
    (
      (global (get-global-analytics))
      (current-service-total (get total-subscriptions service-analytics-data))
      (popular-service (if (> current-service-total 
        (get total-subscriptions (get-service-analytics (get most-popular-service global))))
        service-id
        (get most-popular-service global)))
    )
    (map-set global-analytics u0 {
      total-services: (get total-services global),
      total-active-subscriptions: (+ (get total-active-subscriptions global) u1),
      total-revenue: (+ (get total-revenue global) (get total-revenue service-analytics-data)),
      most-popular-service: popular-service
    })
  )
)


(define-map paused-subscriptions
  { token-id: uint }
  { paused-at-block: uint, remaining-blocks: uint }
)

(define-read-only (is-subscription-paused (token-id uint))
  (is-some (map-get? paused-subscriptions { token-id: token-id }))
)

(define-read-only (get-pause-details (token-id uint))
  (map-get? paused-subscriptions { token-id: token-id })
)

(define-read-only (is-subscription-truly-active (token-id uint))
  (match (map-get? subscriptions { token-id: token-id })
    subscription
    (ok (and 
      (>= (get end-block subscription) stacks-block-height)
      (not (is-subscription-paused token-id))))
    (err err-token-not-found)
  )
)

(define-public (pause-subscription (token-id uint))
  (let
    (
      (subscription (unwrap! (map-get? subscriptions { token-id: token-id }) err-token-not-found))
      (remaining-blocks (- (get end-block subscription) stacks-block-height))
    )
    (asserts! (is-eq (some tx-sender) (nft-get-owner? subscription-nft token-id)) err-not-token-owner)
    (asserts! (>= (get end-block subscription) stacks-block-height) err-subscription-expired)
    (asserts! (not (is-subscription-paused token-id)) err-subscription-already-paused)
    (map-set paused-subscriptions
      { token-id: token-id }
      { paused-at-block: stacks-block-height, remaining-blocks: remaining-blocks }
    )
    (ok true)
  )
)

(define-public (resume-subscription (token-id uint))
  (let
    (
      (subscription (unwrap! (map-get? subscriptions { token-id: token-id }) err-token-not-found))
      (pause-details (unwrap! (map-get? paused-subscriptions { token-id: token-id }) err-subscription-not-paused))
      (new-end-block (+ stacks-block-height (get remaining-blocks pause-details)))
    )
    (asserts! (is-eq (some tx-sender) (nft-get-owner? subscription-nft token-id)) err-not-token-owner)
    (map-set subscriptions
      { token-id: token-id }
      (merge subscription { end-block: new-end-block })
    )
    (map-delete paused-subscriptions { token-id: token-id })
    (ok new-end-block)
  )
)

(define-map referral-claims
  { referee-token-id: uint } bool
)

(define-read-only (has-claimed-referral (referee-token-id uint))
  (is-some (map-get? referral-claims { referee-token-id: referee-token-id }))
)

(define-public (claim-referral-bonus (referee-token-id uint) (referrer-token-id uint))
  (let
    (
      (referee-sub (unwrap! (map-get? subscriptions { token-id: referee-token-id }) err-token-not-found))
      (referrer-sub (unwrap! (map-get? subscriptions { token-id: referrer-token-id }) err-token-not-found))
      (referee-owner (unwrap! (nft-get-owner? subscription-nft referee-token-id) err-token-not-found))
      (referrer-owner (unwrap! (nft-get-owner? subscription-nft referrer-token-id) err-token-not-found))
    )
    (asserts! (is-eq tx-sender referee-owner) err-not-token-owner)
    (asserts! (not (is-eq referee-owner referrer-owner)) err-referral-invalid)
    (asserts! (is-eq (get service-id referee-sub) (get service-id referrer-sub)) err-referral-invalid)
    (asserts! (>= (get end-block referee-sub) stacks-block-height) err-subscription-expired)
    (asserts! (>= (get end-block referrer-sub) stacks-block-height) err-subscription-expired)
    (asserts! (is-none (map-get? referral-claims { referee-token-id: referee-token-id })) err-referral-already-claimed)
    (map-set subscriptions
      { token-id: referee-token-id }
      (merge referee-sub { end-block: (+ (get end-block referee-sub) referral-bonus-blocks) })
    )
    (map-set subscriptions
      { token-id: referrer-token-id }
      (merge referrer-sub { end-block: (+ (get end-block referrer-sub) referral-bonus-blocks) })
    )
    (map-set referral-claims { referee-token-id: referee-token-id } true)
    (ok true)
  )
)

(define-map discount-codes
  { code-hash: (buff 32) }
  {
    service-id: uint,
    discount-percentage: uint,
    max-uses: uint,
    current-uses: uint,
    expiry-block: uint,
    active: bool
  }
)

(define-read-only (get-discount-code (code (string-ascii 20)))
  (map-get? discount-codes { code-hash: (sha256 (unwrap-panic (to-consensus-buff? code))) })
)

(define-read-only (validate-discount-code (code (string-ascii 20)) (service-id uint))
  (match (map-get? discount-codes { code-hash: (sha256 (unwrap-panic (to-consensus-buff? code))) })
    discount
    (ok (and
      (get active discount)
      (is-eq (get service-id discount) service-id)
      (>= (get expiry-block discount) stacks-block-height)
      (< (get current-uses discount) (get max-uses discount))))
    (err err-discount-not-found)
  )
)

(define-public (create-discount-code 
  (code (string-ascii 20)) 
  (service-id uint) 
  (discount-percentage uint) 
  (max-uses uint) 
  (duration-blocks uint))
  (let ((code-hash (sha256 (unwrap-panic (to-consensus-buff? code)))))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-some (map-get? services { service-id: service-id })) err-service-not-found)
    (asserts! (and (> discount-percentage u0) (<= discount-percentage u100)) err-invalid-discount-percentage)
    (map-set discount-codes
      { code-hash: code-hash }
      {
        service-id: service-id,
        discount-percentage: discount-percentage,
        max-uses: max-uses,
        current-uses: u0,
        expiry-block: (+ stacks-block-height duration-blocks),
        active: true
      }
    )
    (ok true)
  )
)

(define-private (apply-discount (original-price uint) (discount-percentage uint))
  (- original-price (/ (* original-price discount-percentage) u100))
)

(define-private (increment-discount-usage (code-hash (buff 32)))
  (match (map-get? discount-codes { code-hash: code-hash })
    discount
    (map-set discount-codes { code-hash: code-hash }
      (merge discount { current-uses: (+ (get current-uses discount) u1) }))
    false
  )
)

(define-public (mint-monthly-with-discount (service-id uint) (discount-code (string-ascii 20)))
  (let
    (
      (code-hash (sha256 (unwrap-panic (to-consensus-buff? discount-code))))
      (discount (unwrap! (map-get? discount-codes { code-hash: code-hash }) err-discount-not-found))
      (token-id (var-get token-id-nonce))
      (service (unwrap! (map-get? services { service-id: service-id }) err-service-not-found))
      (monthly-blocks u4320)
      (discounted-price (apply-discount (get monthly-price service) (get discount-percentage discount)))
    )
    (asserts! (get active service) err-service-not-found)
    (asserts! (get active discount) err-discount-expired)
    (asserts! (is-eq (get service-id discount) service-id) err-service-not-found)
    (asserts! (>= (get expiry-block discount) stacks-block-height) err-discount-expired)
    (asserts! (< (get current-uses discount) (get max-uses discount)) err-discount-max-uses-reached)
    (asserts! (>= (stx-get-balance tx-sender) discounted-price) err-insufficient-payment)
    (try! (stx-transfer? discounted-price tx-sender contract-owner))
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
    (increment-discount-usage code-hash)
    (var-set token-id-nonce (+ token-id u1))
    (ok token-id)
  )
)