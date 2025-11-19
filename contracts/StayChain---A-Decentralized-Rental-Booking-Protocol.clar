(define-constant contract-owner tx-sender)
(define-constant err-not-authorized (err u101))
(define-constant err-listing-not-found (err u102))
(define-constant err-booking-not-found (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-listing-unavailable (err u105))
(define-constant err-booking-already-confirmed (err u106))
(define-constant err-not-booking-guest (err u107))
(define-constant err-not-listing-host (err u108))
(define-constant err-booking-not-active (err u109))
(define-constant err-insufficient-payment (err u110))
(define-constant err-invalid-date-range (err u111))
(define-constant err-pricing-rule-not-found (err u112))

(define-data-var next-listing-id uint u1)
(define-data-var next-booking-id uint u1)
(define-data-var platform-fee-rate uint u250)
(define-data-var next-pricing-rule-id uint u1)

(define-map listings uint {
    host: principal,
    title: (string-ascii 100),
    metadata-uri: (string-ascii 200),
    price-per-night: uint,
    available: bool,
    created-at: uint
})

(define-map bookings uint {
    listing-id: uint,
    guest: principal,
    host: principal,
    check-in: uint,
    check-out: uint,
    total-amount: uint,
    status: (string-ascii 20),
    created-at: uint
})

(define-map reviews {reviewer: principal, reviewed: principal} {
    rating: uint,
    comment: (string-ascii 500),
    created-at: uint
})

(define-map user-ratings principal {
    total-rating: uint,
    review-count: uint
})

(define-map escrowed-funds uint uint)

(define-map pricing-rules uint {
    listing-id: uint,
    start-date: uint,
    end-date: uint,
    price-per-night: uint,
    active: bool,
    created-at: uint
})

(define-map listing-pricing-rules uint (list 20 uint))

(define-public (create-listing (title (string-ascii 100)) (metadata-uri (string-ascii 200)) (price-per-night uint))
    (let ((listing-id (var-get next-listing-id)))
        (asserts! (> price-per-night u0) err-invalid-amount)
        (map-set listings listing-id {
            host: tx-sender,
            title: title,
            metadata-uri: metadata-uri,
            price-per-night: price-per-night,
            available: true,
            created-at: stacks-block-height
        })
        (map-set listing-pricing-rules listing-id (list))
        (var-set next-listing-id (+ listing-id u1))
        (ok listing-id)
    )
)

(define-public (update-listing-availability (listing-id uint) (available bool))
    (let ((listing (unwrap! (map-get? listings listing-id) err-listing-not-found)))
        (asserts! (is-eq (get host listing) tx-sender) err-not-authorized)
        (map-set listings listing-id (merge listing {available: available}))
        (ok true)
    )
)
(define-public (update-listing-details (listing-id uint) (new-title (string-ascii 100)) (new-metadata-uri (string-ascii 200)) (new-price-per-night uint))
    (let ((listing (unwrap! (map-get? listings listing-id) err-listing-not-found)))
        (asserts! (is-eq (get host listing) tx-sender) err-not-authorized)
        (asserts! (> new-price-per-night u0) err-invalid-amount)
        (map-set listings listing-id (merge listing {
            title: new-title,
            metadata-uri: new-metadata-uri,
            price-per-night: new-price-per-night
        }))
        (ok true)
    )
)

(define-public (book-listing (listing-id uint) (check-in uint) (check-out uint))
    (let (
        (listing (unwrap! (map-get? listings listing-id) err-listing-not-found))
        (nights (- check-out check-in))
        (dynamic-price (get-dynamic-pricing listing-id check-in check-out))
        (total-amount (* nights dynamic-price))
        (platform-fee (/ (* total-amount (var-get platform-fee-rate)) u10000))
        (booking-id (var-get next-booking-id))
    )
        (asserts! (get available listing) err-listing-unavailable)
        (asserts! (> nights u0) err-invalid-amount)
        (asserts! (not (is-eq tx-sender (get host listing))) err-not-authorized)
        (asserts! (not (is-booking-in-blackout listing-id check-in check-out)) err-listing-unavailable)

        (try! (stx-transfer? (+ total-amount platform-fee) tx-sender (as-contract tx-sender)))

        (map-set bookings booking-id {
            listing-id: listing-id,
            guest: tx-sender,
            host: (get host listing),
            check-in: check-in,
            check-out: check-out,
            total-amount: total-amount,
            status: "pending",
            created-at: stacks-block-height
        })

        (map-set escrowed-funds booking-id total-amount)
        (var-set next-booking-id (+ booking-id u1))
        (ok booking-id)
    )
)

(define-public (confirm-checkin (booking-id uint))
    (let ((booking (unwrap! (map-get? bookings booking-id) err-booking-not-found)))
        (asserts! (is-eq tx-sender (get host booking)) err-not-listing-host)
        (asserts! (is-eq (get status booking) "pending") err-booking-already-confirmed)
        (asserts! (>= stacks-block-height (get check-in booking)) err-booking-not-active)
        
        (let ((escrowed-amount (unwrap! (map-get? escrowed-funds booking-id) err-booking-not-found)))
            (try! (as-contract (stx-transfer? escrowed-amount tx-sender (get host booking))))
            (map-delete escrowed-funds booking-id)
            (map-set bookings booking-id (merge booking {status: "confirmed"}))
            (ok true)
        )
    )
)

(define-public (cancel-booking (booking-id uint))
    (let ((booking (unwrap! (map-get? bookings booking-id) err-booking-not-found)))
        (asserts! (is-eq tx-sender (get guest booking)) err-not-booking-guest)
        (asserts! (is-eq (get status booking) "pending") err-booking-already-confirmed)
        (asserts! (< stacks-block-height (get check-in booking)) err-booking-not-active)
        
        (let ((escrowed-amount (unwrap! (map-get? escrowed-funds booking-id) err-booking-not-found)))
            (try! (as-contract (stx-transfer? escrowed-amount tx-sender (get guest booking))))
            (map-delete escrowed-funds booking-id)
            (map-set bookings booking-id (merge booking {status: "cancelled"}))
            (ok true)
        )
    )
)

(define-public (leave-review (reviewed principal) (rating uint) (comment (string-ascii 500)))
    (begin
        (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-amount)
        (asserts! (not (is-eq tx-sender reviewed)) err-not-authorized)
        
        (map-set reviews {reviewer: tx-sender, reviewed: reviewed} {
            rating: rating,
            comment: comment,
            created-at: stacks-block-height
        })
        
        (let ((current-ratings (default-to {total-rating: u0, review-count: u0} (map-get? user-ratings reviewed))))
            (map-set user-ratings reviewed {
                total-rating: (+ (get total-rating current-ratings) rating),
                review-count: (+ (get review-count current-ratings) u1)
            })
        )
        (ok true)
    )
)

(define-public (set-platform-fee-rate (new-rate uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-not-authorized)
        (asserts! (<= new-rate u1000) err-invalid-amount)
        (var-set platform-fee-rate new-rate)
        (ok true)
    )
)

(define-read-only (get-listing (listing-id uint))
    (map-get? listings listing-id)
)

(define-read-only (get-booking (booking-id uint))
    (map-get? bookings booking-id)
)

(define-read-only (get-review (reviewer principal) (reviewed principal))
    (map-get? reviews {reviewer: reviewer, reviewed: reviewed})
)

(define-read-only (get-user-rating (user principal))
    (let ((ratings (default-to {total-rating: u0, review-count: u0} (map-get? user-ratings user))))
        (if (> (get review-count ratings) u0)
            (some (/ (get total-rating ratings) (get review-count ratings)))
            none
        )
    )
)

(define-read-only (get-user-review-count (user principal))
    (let ((ratings (default-to {total-rating: u0, review-count: u0} (map-get? user-ratings user))))
        (get review-count ratings)
    )
)

(define-read-only (get-platform-fee-rate)
    (var-get platform-fee-rate)
)

(define-read-only (get-next-listing-id)
    (var-get next-listing-id)
)

(define-read-only (get-next-booking-id)
    (var-get next-booking-id)
)

(define-read-only (calculate-booking-cost (listing-id uint) (nights uint))
    (let ((listing (unwrap! (map-get? listings listing-id) err-listing-not-found)))
        (let (
            (total-amount (* nights (get price-per-night listing)))
            (platform-fee (/ (* total-amount (var-get platform-fee-rate)) u10000))
        )
            (ok {total-amount: total-amount, platform-fee: platform-fee, grand-total: (+ total-amount platform-fee)})
        )
    )
)

(define-public (create-pricing-rule (listing-id uint) (start-date uint) (end-date uint) (price-per-night uint))
    (let (
        (listing (unwrap! (map-get? listings listing-id) err-listing-not-found))
        (rule-id (var-get next-pricing-rule-id))
        (current-rules (default-to (list) (map-get? listing-pricing-rules listing-id)))
    )
        (asserts! (is-eq (get host listing) tx-sender) err-not-authorized)
        (asserts! (< start-date end-date) err-invalid-date-range)
        (asserts! (> price-per-night u0) err-invalid-amount)
        (asserts! (< (len current-rules) u20) err-invalid-amount)
        
        (map-set pricing-rules rule-id {
            listing-id: listing-id,
            start-date: start-date,
            end-date: end-date,
            price-per-night: price-per-night,
            active: true,
            created-at: stacks-block-height
        })
        
        (map-set listing-pricing-rules listing-id (unwrap! (as-max-len? (append current-rules rule-id) u20) err-invalid-amount))
        (var-set next-pricing-rule-id (+ rule-id u1))
        (ok rule-id)
    )
)

(define-public (toggle-pricing-rule (rule-id uint))
    (let ((rule (unwrap! (map-get? pricing-rules rule-id) err-pricing-rule-not-found)))
        (let ((listing (unwrap! (map-get? listings (get listing-id rule)) err-listing-not-found)))
            (asserts! (is-eq (get host listing) tx-sender) err-not-authorized)
            (map-set pricing-rules rule-id (merge rule {active: (not (get active rule))}))
            (ok true)
        )
    )
)

(define-public (remove-pricing-rule (rule-id uint))
    (let ((rule (unwrap! (map-get? pricing-rules rule-id) err-pricing-rule-not-found)))
        (let ((listing (unwrap! (map-get? listings (get listing-id rule)) err-listing-not-found)))
            (asserts! (is-eq (get host listing) tx-sender) err-not-authorized)
            (map-set pricing-rules rule-id (merge rule {active: false}))
            (ok true)
        )
    )
)

(define-private (get-dynamic-pricing (listing-id uint) (check-in uint) (check-out uint))
    (let (
        (listing (unwrap-panic (map-get? listings listing-id)))
        (base-price (get price-per-night listing))
        (pricing-rules-ids (default-to (list) (map-get? listing-pricing-rules listing-id)))
        (result (fold calculate-weighted-price pricing-rules-ids {total-price: u0, total-nights: u0, check-in: check-in, check-out: check-out, base-price: base-price, listing-id: listing-id}))
        (total-nights (- check-out check-in))
    )
        (if (> (get total-nights result) u0)
            (/ (get total-price result) (get total-nights result))
            base-price
        )
    )
)

(define-private (calculate-weighted-price (rule-id uint) (acc {total-price: uint, total-nights: uint, check-in: uint, check-out: uint, base-price: uint, listing-id: uint}))
    (match (map-get? pricing-rules rule-id)
        rule (if (and 
                    (get active rule)
                    (is-eq (get listing-id rule) (get listing-id acc))
                    (< (get start-date rule) (get check-out acc))
                    (> (get end-date rule) (get check-in acc))
                 )
                 (let (
                    (overlap-start (if (> (get start-date rule) (get check-in acc)) (get start-date rule) (get check-in acc)))
                    (overlap-end (if (< (get end-date rule) (get check-out acc)) (get end-date rule) (get check-out acc)))
                    (overlap-nights (- overlap-end overlap-start))
                 )
                    {
                        total-price: (+ (get total-price acc) (* overlap-nights (get price-per-night rule))),
                        total-nights: (+ (get total-nights acc) overlap-nights),
                        check-in: (get check-in acc),
                        check-out: (get check-out acc),
                        base-price: (get base-price acc),
                        listing-id: (get listing-id acc)
                    }
                 )
                 acc
              )
        acc
    )
)

(define-read-only (get-pricing-rule (rule-id uint))
    (map-get? pricing-rules rule-id)
)

(define-read-only (get-listing-pricing-rules (listing-id uint))
    (map-get? listing-pricing-rules listing-id)
)

(define-read-only (get-next-pricing-rule-id)
    (var-get next-pricing-rule-id)
)

(define-read-only (calculate-dynamic-booking-cost (listing-id uint) (check-in uint) (check-out uint))
    (let (
        (listing (unwrap! (map-get? listings listing-id) err-listing-not-found))
        (nights (- check-out check-in))
        (dynamic-price (get-dynamic-pricing listing-id check-in check-out))
        (total-amount (* nights dynamic-price))
        (platform-fee (/ (* total-amount (var-get platform-fee-rate)) u10000))
    )
        (ok {
            nights: nights,
            price-per-night: dynamic-price,
            total-amount: total-amount,
            platform-fee: platform-fee,
            grand-total: (+ total-amount platform-fee)
        })
    )
)

(define-map listing-blackout-dates uint (list 10 {start-date: uint, end-date: uint}))

(define-public (add-blackout-date (listing-id uint) (start-date uint) (end-date uint))
    (let (
        (listing (unwrap! (map-get? listings listing-id) err-listing-not-found))
        (current-blackouts (default-to (list) (map-get? listing-blackout-dates listing-id)))
    )
        (asserts! (is-eq (get host listing) tx-sender) err-not-authorized)
        (asserts! (< start-date end-date) err-invalid-date-range)
        (asserts! (< (len current-blackouts) u10) err-invalid-amount)
        (map-set listing-blackout-dates listing-id (unwrap! (as-max-len? (append current-blackouts {start-date: start-date, end-date: end-date}) u10) err-invalid-amount))
        (ok true)
    )
)

(define-public (remove-blackout-date (listing-id uint) (index uint))
    (let (
        (listing (unwrap! (map-get? listings listing-id) err-listing-not-found))
        (current-blackouts (default-to (list) (map-get? listing-blackout-dates listing-id)))
    )
        (asserts! (is-eq (get host listing) tx-sender) err-not-authorized)
        (asserts! (< index (len current-blackouts)) err-invalid-amount)
        (let ((new-blackouts (unwrap! (as-max-len? (append (take current-blackouts index) (drop current-blackouts (+ index u1))) u10) err-invalid-amount)))
            (map-set listing-blackout-dates listing-id new-blackouts)
            (ok true)
        )
    )
)

(define-private (is-date-range-overlapping (start1 uint) (end1 uint) (start2 uint) (end2 uint))
    (or (and (<= start1 start2) (< start2 end1))
        (and (< start1 start2) (<= start2 end1))
        (and (<= start2 start1) (< start1 end2))
        (and (< start2 start1) (<= start1 end2))
    )
)

(define-private (is-booking-in-blackout (listing-id uint) (check-in uint) (check-out uint))
    (let ((blackouts (default-to (list) (map-get? listing-blackout-dates listing-id))))
        (fold check-blackout-overlap blackouts {acc: false, check-in: check-in, check-out: check-out})
    )
)

(define-private (check-blackout-overlap (blackout {start-date: uint, end-date: uint}) (state {acc: bool, check-in: uint, check-out: uint}))
    (let ((overlap (is-date-range-overlapping (get start-date blackout) (get end-date blackout) (get check-in state) (get check-out state))))
        {acc: (or (get acc state) overlap), check-in: (get check-in state), check-out: (get check-out state)}
    )
)

(define-constant err-dispute-not-found (err u113))
(define-constant err-dispute-already-resolved (err u114))
(define-constant err-not-booking-party (err u115))
(define-constant err-invalid-dispute-status (err u116))

(define-data-var next-dispute-id uint u1)

(define-map disputes uint {
    booking-id: uint,
    raiser: principal,
    reason: (string-ascii 200),
    status: (string-ascii 20),
    resolution: (optional (string-ascii 200)),
    created-at: uint
})

(define-public (raise-dispute (booking-id uint) (reason (string-ascii 200)))
    (let ((booking (unwrap! (map-get? bookings booking-id) err-booking-not-found))
          (dispute-id (var-get next-dispute-id)))
        (asserts! (or (is-eq tx-sender (get guest booking)) (is-eq tx-sender (get host booking))) err-not-booking-party)
        (asserts! (is-eq (get status booking) "confirmed") err-booking-not-active)
        (map-set disputes dispute-id {
            booking-id: booking-id,
            raiser: tx-sender,
            reason: reason,
            status: "open",
            resolution: none,
            created-at: stacks-block-height
        })
        (var-set next-dispute-id (+ dispute-id u1))
        (ok dispute-id)
    )
)

(define-public (resolve-dispute (dispute-id uint) (resolution (string-ascii 200)) (refund-guest uint) (pay-host uint))
    (let ((dispute (unwrap! (map-get? disputes dispute-id) err-dispute-not-found))
          (booking (unwrap! (map-get? bookings (get booking-id dispute)) err-booking-not-found))
          (escrowed-amount (default-to u0 (map-get? escrowed-funds (get booking-id dispute)))))
        (asserts! (is-eq tx-sender contract-owner) err-not-authorized)
        (asserts! (is-eq (get status dispute) "open") err-dispute-already-resolved)
        (asserts! (<= (+ refund-guest pay-host) escrowed-amount) err-insufficient-payment)
        (if (> refund-guest u0)
            (try! (as-contract (stx-transfer? refund-guest tx-sender (get guest booking))))
            true
        )
        (if (> pay-host u0)
            (try! (as-contract (stx-transfer? pay-host tx-sender (get host booking))))
            true
        )
        (map-set escrowed-funds (get booking-id dispute) (- escrowed-amount (+ refund-guest pay-host)))
        (map-set disputes dispute-id (merge dispute {status: "resolved", resolution: (some resolution)}))
        (ok true)
    )
)

(define-read-only (get-dispute (dispute-id uint))
    (map-get? disputes dispute-id)
)

(define-read-only (get-next-dispute-id)
    (var-get next-dispute-id)
)


