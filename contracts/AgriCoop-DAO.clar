(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-EQUIPMENT-NOT-AVAILABLE (err u103))
(define-constant ERR-INVALID-PROPOSAL (err u104))
(define-constant ERR-ALREADY-VOTED (err u105))
(define-constant ERR-EQUIPMENT-NOT-RENTED (err u106))
(define-constant ERR-PRODUCT-NOT-AVAILABLE (err u107))
(define-constant ERR-INSUFFICIENT-STOCK (err u108))
(define-constant ERR-INVALID-PRICE (err u109))
(define-constant ERR-POLICY-NOT-FOUND (err u110))
(define-constant ERR-CLAIM-NOT-FOUND (err u111))
(define-constant ERR-POLICY-EXPIRED (err u112))
(define-constant ERR-INSUFFICIENT-PREMIUM-POOL (err u113))
(define-constant ERR-CLAIM-ALREADY-PROCESSED (err u114))
(define-constant ERR-INVALID-COVERAGE-TYPE (err u115))

(define-data-var dao-admin principal tx-sender)
(define-data-var membership-fee uint u1000)
(define-data-var proposal-threshold uint u5)
(define-data-var voting-period uint u144)

(define-map members
    principal
    {
        balance: uint,
        joined-height: uint,
        equipment-rentals: (list 10 uint),
        voting-power: uint,
        reputation-score: uint,
    }
)

(define-map equipment
    uint
    {
        name: (string-ascii 50),
        daily-rate: uint,
        available: bool,
        current-renter: (optional principal),
        maintenance-due: uint,
    }
)

(define-map proposals
    uint
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        amount: uint,
        start-height: uint,
        end-height: uint,
        executed: bool,
        yes-votes: uint,
        no-votes: uint,
    }
)

(define-map votes
    {
        proposal-id: uint,
        voter: principal,
    }
    bool
)

(define-map marketplace-products
    uint
    {
        seller: principal,
        name: (string-ascii 50),
        price-per-unit: uint,
        available-quantity: uint,
        total-sold: uint,
        revenue-generated: uint,
    }
)

(define-map member-contributions
    principal
    {
        total-products-sold: uint,
        total-revenue-generated: uint,
        last-payout-height: uint,
    }
)

(define-map insurance-policies
    uint
    {
        holder: principal,
        coverage-type: uint,
        premium: uint,
        coverage-amount: uint,
        start-height: uint,
        end-height: uint,
        active: bool,
    }
)

(define-map insurance-claims
    uint
    {
        claimant: principal,
        policy-id: uint,
        claim-type: (string-ascii 50),
        amount-requested: uint,
        filed-height: uint,
        processed: bool,
        approved: bool,
    }
)

(define-data-var next-proposal-id uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var next-equipment-id uint u0)
(define-data-var next-product-id uint u0)
(define-data-var total-revenue-pool uint u0)
(define-data-var insurance-pool uint u0)
(define-data-var next-policy-id uint u1)
(define-data-var next-claim-id uint u1)

(define-public (join-dao)
    (let ((current-height burn-block-height))
        (try! (stx-transfer? (var-get membership-fee) tx-sender (as-contract tx-sender)))
        (map-set members tx-sender {
            balance: u0,
            joined-height: current-height,
            equipment-rentals: (list),
            voting-power: u1,
            reputation-score: u100,
        })
        (var-set treasury-balance
            (+ (var-get treasury-balance) (var-get membership-fee))
        )
        (ok true)
    )
)

(define-public (deposit-treasury-balance (amount uint))
    (let (
            (member-data (unwrap! (map-get? members tx-sender) ERR-NOT-AUTHORIZED))
            (new-balance (+ (get balance member-data) amount))
        )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (map-set members tx-sender
            (merge member-data { balance: new-balance })
        )
        (var-set treasury-balance (+ (var-get treasury-balance) amount))
        (ok new-balance)
    )
)

(define-public (withdraw-treasury-balance (amount uint))
    (let (
            (member-data (unwrap! (map-get? members tx-sender) ERR-NOT-AUTHORIZED))
            (recipient tx-sender)
        )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= (get balance member-data) amount) ERR-INSUFFICIENT-BALANCE)
        (asserts! (>= (var-get treasury-balance) amount) ERR-INSUFFICIENT-BALANCE)
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        (map-set members recipient
            (merge member-data { balance: (- (get balance member-data) amount) })
        )
        (var-set treasury-balance (- (var-get treasury-balance) amount))
        (ok amount)
    )
)

(define-public (add-equipment
        (name (string-ascii 50))
        (daily-rate uint)
    )
    (begin
        (asserts! (is-eq tx-sender (var-get dao-admin)) ERR-NOT-AUTHORIZED)
        (map-set equipment (var-get next-equipment-id) {
            name: name,
            daily-rate: daily-rate,
            available: true,
            current-renter: none,
            maintenance-due: u0,
        })
        (var-set next-equipment-id (+ (var-get next-equipment-id) u1))
        (ok true)
    )
)

(define-public (rent-equipment
        (equipment-id uint)
        (rental-days uint)
    )
    (let (
            (equipment-data (unwrap! (map-get? equipment equipment-id)
                ERR-EQUIPMENT-NOT-AVAILABLE
            ))
            (member-data (unwrap! (map-get? members tx-sender) ERR-NOT-AUTHORIZED))
            (total-cost (* (get daily-rate equipment-data) rental-days))
        )
        (asserts! (get available equipment-data) ERR-EQUIPMENT-NOT-AVAILABLE)
        (asserts! (>= (get balance member-data) total-cost)
            ERR-INSUFFICIENT-BALANCE
        )

        (map-set equipment equipment-id
            (merge equipment-data {
                available: false,
                current-renter: (some tx-sender),
                maintenance-due: (+ (get maintenance-due equipment-data) rental-days),
            })
        )

        (map-set members tx-sender
            (merge member-data {
                balance: (- (get balance member-data) total-cost),
                equipment-rentals: (unwrap-panic (as-max-len?
                    (append (get equipment-rentals member-data) equipment-id)
                    u10
                )),
            })
        )
        (ok true)
    )
)

(define-public (create-proposal
        (title (string-ascii 100))
        (description (string-ascii 500))
        (amount uint)
    )
    (let (
            (proposer-data (unwrap! (map-get? members tx-sender) ERR-NOT-AUTHORIZED))
            (current-height burn-block-height)
        )
        (asserts!
            (>= (get voting-power proposer-data) (var-get proposal-threshold))
            ERR-INVALID-PROPOSAL
        )

        (map-set proposals (var-get next-proposal-id) {
            proposer: tx-sender,
            title: title,
            description: description,
            amount: amount,
            start-height: current-height,
            end-height: (+ current-height (var-get voting-period)),
            executed: false,
            yes-votes: u0,
            no-votes: u0,
        })
        (var-set next-proposal-id (+ (var-get next-proposal-id) u1))
        (ok true)
    )
)

(define-public (vote
        (proposal-id uint)
        (vote-bool bool)
    )
    (let (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-INVALID-PROPOSAL))
            (voter-data (unwrap! (map-get? members tx-sender) ERR-NOT-AUTHORIZED))
            (current-height burn-block-height)
        )
        (asserts! (< current-height (get end-height proposal))
            ERR-INVALID-PROPOSAL
        )
        (asserts!
            (not (default-to false
                (map-get? votes {
                    proposal-id: proposal-id,
                    voter: tx-sender,
                })
            ))
            ERR-ALREADY-VOTED
        )

        (map-set votes {
            proposal-id: proposal-id,
            voter: tx-sender,
        }
            vote-bool
        )
        (map-set proposals proposal-id
            (merge proposal {
                yes-votes: (if vote-bool
                    (+ (get yes-votes proposal) u1)
                    (get yes-votes proposal)
                ),
                no-votes: (if vote-bool
                    (get no-votes proposal)
                    (+ (get no-votes proposal) u1)
                ),
            })
        )
        (ok true)
    )
)

(define-read-only (get-member-info (member principal))
    (map-get? members member)
)

(define-read-only (get-equipment-info (equipment-id uint))
    (map-get? equipment equipment-id)
)

(define-read-only (get-proposal-info (proposal-id uint))
    (map-get? proposals proposal-id)
)

(define-public (return-equipment (equipment-id uint))
    (let (
            (equipment-data (unwrap! (map-get? equipment equipment-id)
                ERR-EQUIPMENT-NOT-AVAILABLE
            ))
            (member-data (unwrap! (map-get? members tx-sender) ERR-NOT-AUTHORIZED))
        )
        (asserts! (is-eq (get current-renter equipment-data) (some tx-sender))
            ERR-EQUIPMENT-NOT-RENTED
        )

        (map-set equipment equipment-id
            (merge equipment-data {
                available: true,
                current-renter: none,
            })
        )

        (map-set members tx-sender
            (merge member-data { reputation-score: (+ (get reputation-score member-data) u10) })
        )
        (ok true)
    )
)

(define-public (participate-in-voting (proposal-id uint))
    (let ((member-data (unwrap! (map-get? members tx-sender) ERR-NOT-AUTHORIZED)))
        (map-set members tx-sender
            (merge member-data {
                reputation-score: (+ (get reputation-score member-data) u5),
                voting-power: (+ (get voting-power member-data)
                    (if (>= (get reputation-score member-data) u200)
                        u1
                        u0
                    )),
            })
        )
        (ok true)
    )
)

(define-public (calculate-rental-discount (equipment-id uint))
    (let (
            (member-data (unwrap! (map-get? members tx-sender) ERR-NOT-AUTHORIZED))
            (equipment-data (unwrap! (map-get? equipment equipment-id)
                ERR-EQUIPMENT-NOT-AVAILABLE
            ))
            (base-rate (get daily-rate equipment-data))
            (reputation (get reputation-score member-data))
        )
        (ok (if (>= reputation u300)
            (/ (* base-rate u85) u100)
            (if (>= reputation u200)
                (/ (* base-rate u90) u100)
                (if (>= reputation u150)
                    (/ (* base-rate u95) u100)
                    base-rate
                )
            )
        ))
    )
)

(define-read-only (get-member-reputation (member principal))
    (match (map-get? members member)
        member-data (ok (get reputation-score member-data))
        (err ERR-NOT-AUTHORIZED)
    )
)

(define-public (list-product
        (name (string-ascii 50))
        (price-per-unit uint)
        (quantity uint)
    )
    (let ((member-data (unwrap! (map-get? members tx-sender) ERR-NOT-AUTHORIZED)))
        (asserts! (> price-per-unit u0) ERR-INVALID-PRICE)
        (asserts! (> quantity u0) ERR-INVALID-AMOUNT)

        (map-set marketplace-products (var-get next-product-id) {
            seller: tx-sender,
            name: name,
            price-per-unit: price-per-unit,
            available-quantity: quantity,
            total-sold: u0,
            revenue-generated: u0,
        })

        (var-set next-product-id (+ (var-get next-product-id) u1))
        (ok true)
    )
)

(define-public (purchase-product
        (product-id uint)
        (quantity uint)
    )
    (let (
            (product-data (unwrap! (map-get? marketplace-products product-id)
                ERR-PRODUCT-NOT-AVAILABLE
            ))
            (buyer-data (unwrap! (map-get? members tx-sender) ERR-NOT-AUTHORIZED))
            (total-cost (* (get price-per-unit product-data) quantity))
            (seller-revenue (/ (* total-cost u70) u100))
            (dao-share (- total-cost seller-revenue))
        )
        (asserts! (>= (get available-quantity product-data) quantity)
            ERR-INSUFFICIENT-STOCK
        )
        (asserts! (>= (get balance buyer-data) total-cost)
            ERR-INSUFFICIENT-BALANCE
        )

        (try! (stx-transfer? seller-revenue tx-sender (get seller product-data)))
        (try! (stx-transfer? dao-share tx-sender (as-contract tx-sender)))

        (map-set marketplace-products product-id
            (merge product-data {
                available-quantity: (- (get available-quantity product-data) quantity),
                total-sold: (+ (get total-sold product-data) quantity),
                revenue-generated: (+ (get revenue-generated product-data) seller-revenue),
            })
        )

        (map-set members tx-sender
            (merge buyer-data { balance: (- (get balance buyer-data) total-cost) })
        )

        (let ((current-contributions (default-to {
                total-products-sold: u0,
                total-revenue-generated: u0,
                last-payout-height: u0,
            }
                (map-get? member-contributions (get seller product-data))
            )))
            (map-set member-contributions (get seller product-data)
                (merge current-contributions {
                    total-products-sold: (+ (get total-products-sold current-contributions) quantity),
                    total-revenue-generated: (+ (get total-revenue-generated current-contributions)
                        seller-revenue
                    ),
                })
            )
        )

        (var-set total-revenue-pool (+ (var-get total-revenue-pool) dao-share))
        (ok true)
    )
)

(define-public (distribute-revenue-share (member principal))
    (let (
            (member-data (unwrap! (map-get? members member) ERR-NOT-AUTHORIZED))
            (contributions (default-to {
                total-products-sold: u0,
                total-revenue-generated: u0,
                last-payout-height: u0,
            }
                (map-get? member-contributions member)
            ))
            (reputation (get reputation-score member-data))
            (base-share (/ (var-get total-revenue-pool) u100))
            (reputation-multiplier (if (>= reputation u300)
                u3
                (if (>= reputation u200)
                    u2
                    u1
                )
            ))
            (contribution-bonus (/ (get total-revenue-generated contributions) u10))
            (total-payout (+ (* base-share reputation-multiplier) contribution-bonus))
            (current-height burn-block-height)
        )
        (asserts!
            (>= (- current-height (get last-payout-height contributions)) u144)
            ERR-NOT-AUTHORIZED
        )
        (asserts! (> total-payout u0) ERR-INVALID-AMOUNT)
        (asserts! (>= (var-get total-revenue-pool) total-payout)
            ERR-INSUFFICIENT-BALANCE
        )

        (try! (as-contract (stx-transfer? total-payout tx-sender member)))

        (map-set member-contributions member
            (merge contributions { last-payout-height: current-height })
        )

        (var-set total-revenue-pool (- (var-get total-revenue-pool) total-payout))
        (ok total-payout)
    )
)

(define-read-only (get-product-info (product-id uint))
    (map-get? marketplace-products product-id)
)

(define-read-only (get-member-contributions (member principal))
    (map-get? member-contributions member)
)

(define-read-only (get-revenue-pool)
    (var-get total-revenue-pool)
)

(define-read-only (calculate-member-payout (member principal))
    (let (
            (member-data (unwrap! (map-get? members member) ERR-NOT-AUTHORIZED))
            (contributions (default-to {
                total-products-sold: u0,
                total-revenue-generated: u0,
                last-payout-height: u0,
            }
                (map-get? member-contributions member)
            ))
            (reputation (get reputation-score member-data))
            (base-share (/ (var-get total-revenue-pool) u100))
            (reputation-multiplier (if (>= reputation u300)
                u3
                (if (>= reputation u200)
                    u2
                    u1
                )
            ))
            (contribution-bonus (/ (get total-revenue-generated contributions) u10))
        )
        (ok (+ (* base-share reputation-multiplier) contribution-bonus))
    )
)

;; ===== AGRICULTURAL INSURANCE SYSTEM =====

(define-public (purchase-insurance-policy
        (coverage-type uint)
        (coverage-amount uint)
        (policy-duration uint)
    )
    (let (
            (member-data (unwrap! (map-get? members tx-sender) ERR-NOT-AUTHORIZED))
            (premium (unwrap! (calculate-premium coverage-type coverage-amount)
                ERR-INVALID-COVERAGE-TYPE
            ))
            (current-height burn-block-height)
            (policy-id (var-get next-policy-id))
        )
        (asserts! (and (>= coverage-type u1) (<= coverage-type u3))
            ERR-INVALID-COVERAGE-TYPE
        )
        (asserts! (> coverage-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (> policy-duration u0) ERR-INVALID-AMOUNT)

        (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))

        (map-set insurance-policies policy-id {
            holder: tx-sender,
            coverage-type: coverage-type,
            premium: premium,
            coverage-amount: coverage-amount,
            start-height: current-height,
            end-height: (+ current-height policy-duration),
            active: true,
        })

        (var-set insurance-pool (+ (var-get insurance-pool) premium))
        (var-set next-policy-id (+ policy-id u1))
        (ok policy-id)
    )
)

(define-public (file-insurance-claim
        (policy-id uint)
        (claim-type (string-ascii 50))
        (amount-requested uint)
    )
    (let (
            (policy-data (unwrap! (map-get? insurance-policies policy-id) ERR-POLICY-NOT-FOUND))
            (current-height burn-block-height)
            (claim-id (var-get next-claim-id))
        )
        (asserts! (is-eq (get holder policy-data) tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (get active policy-data) ERR-POLICY-EXPIRED)
        (asserts! (< current-height (get end-height policy-data))
            ERR-POLICY-EXPIRED
        )
        (asserts! (> amount-requested u0) ERR-INVALID-AMOUNT)
        (asserts! (<= amount-requested (get coverage-amount policy-data))
            ERR-INVALID-AMOUNT
        )

        (map-set insurance-claims claim-id {
            claimant: tx-sender,
            policy-id: policy-id,
            claim-type: claim-type,
            amount-requested: amount-requested,
            filed-height: current-height,
            processed: false,
            approved: false,
        })

        (var-set next-claim-id (+ claim-id u1))
        (ok claim-id)
    )
)

(define-public (process-insurance-claim
        (claim-id uint)
        (approve bool)
    )
    (let (
            (claim-data (unwrap! (map-get? insurance-claims claim-id) ERR-CLAIM-NOT-FOUND))
            (policy-data (unwrap! (map-get? insurance-policies (get policy-id claim-data))
                ERR-POLICY-NOT-FOUND
            ))
            (amount (get amount-requested claim-data))
        )
        (asserts! (is-eq tx-sender (var-get dao-admin)) ERR-NOT-AUTHORIZED)
        (asserts! (not (get processed claim-data)) ERR-CLAIM-ALREADY-PROCESSED)

        (if approve
            (begin
                (asserts! (>= (var-get insurance-pool) amount)
                    ERR-INSUFFICIENT-PREMIUM-POOL
                )
                (try! (as-contract (stx-transfer? amount tx-sender (get claimant claim-data))))
                (var-set insurance-pool (- (var-get insurance-pool) amount))
            )
            ;; If claim is denied, no payout
            true
        )

        (map-set insurance-claims claim-id
            (merge claim-data {
                processed: true,
                approved: approve,
            })
        )

        (ok approve)
    )
)

(define-read-only (calculate-premium
        (coverage-type uint)
        (coverage-amount uint)
    )
    (if (and (>= coverage-type u1) (<= coverage-type u3))
        (let ((base-rate (if (is-eq coverage-type u1)
                u5 ;; Crop insurance: 5% of coverage
                (if (is-eq coverage-type u2)
                    u8 ;; Equipment insurance: 8% of coverage
                    u6 ;; Livestock insurance: 6% of coverage
                )
            )))
            (ok (/ (* coverage-amount base-rate) u100))
        )
        (err ERR-INVALID-COVERAGE-TYPE)
    )
)

(define-read-only (get-insurance-policy (policy-id uint))
    (map-get? insurance-policies policy-id)
)

(define-read-only (get-insurance-claim (claim-id uint))
    (map-get? insurance-claims claim-id)
)

(define-read-only (get-insurance-pool-balance)
    (var-get insurance-pool)
)

(define-read-only (get-member-dashboard (member principal))
    (match (map-get? members member)
        member-data (let (
                (contributions (default-to {
                    total-products-sold: u0,
                    total-revenue-generated: u0,
                    last-payout-height: u0,
                }
                    (map-get? member-contributions member)
                ))
                (payout-response (calculate-member-payout member))
            )
            (match payout-response
                payout (some {
                    member: member,
                    balance: (get balance member-data),
                    joined-height: (get joined-height member-data),
                    voting-power: (get voting-power member-data),
                    reputation-score: (get reputation-score member-data),
                    total-products-sold: (get total-products-sold contributions),
                    total-revenue-generated: (get total-revenue-generated contributions),
                    pending-payout: payout,
                })
                err-code (some {
                    member: member,
                    balance: (get balance member-data),
                    joined-height: (get joined-height member-data),
                    voting-power: (get voting-power member-data),
                    reputation-score: (get reputation-score member-data),
                    total-products-sold: (get total-products-sold contributions),
                    total-revenue-generated: (get total-revenue-generated contributions),
                    pending-payout: u0,
                })
            )
        )
        none
    )
)
