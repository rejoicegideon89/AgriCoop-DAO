(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-EQUIPMENT-NOT-AVAILABLE (err u103))
(define-constant ERR-INVALID-PROPOSAL (err u104))
(define-constant ERR-ALREADY-VOTED (err u105))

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

(define-data-var next-proposal-id uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var next-equipment-id uint u0)

(define-public (join-dao)
    (let ((current-height burn-block-height))
        (try! (stx-transfer? (var-get membership-fee) tx-sender (as-contract tx-sender)))
        (map-set members tx-sender {
            balance: u0,
            joined-height: current-height,
            equipment-rentals: (list),
            voting-power: u1,
        })
        (var-set treasury-balance
            (+ (var-get treasury-balance) (var-get membership-fee))
        )
        (ok true)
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
