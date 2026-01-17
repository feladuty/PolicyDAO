;; title: PolicyDAO
;; version: 1.0.0
;; summary: Academic policy voting platform for transparent institutional decision-making
;; description: Enables community participation in policy proposals with escrow-locked implementation

;; ========================================
;; CONSTANTS
;; ========================================

;; Contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Error codes
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_POLICY_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_VOTED (err u102))
(define-constant ERR_VOTING_CLOSED (err u103))
(define-constant ERR_VOTING_ACTIVE (err u104))
(define-constant ERR_INSUFFICIENT_ESCROW (err u105))
(define-constant ERR_POLICY_NOT_APPROVED (err u106))
(define-constant ERR_ESCROW_NOT_RELEASED (err u107))
(define-constant ERR_INVALID_AMOUNT (err u108))
(define-constant ERR_NOT_MEMBER (err u109))
(define-constant ERR_ALREADY_MEMBER (err u110))
(define-constant ERR_ESCROW_ALREADY_FUNDED (err u111))
(define-constant ERR_TRANSFER_FAILED (err u112))

;; Policy status constants
(define-constant STATUS_DRAFT u0)
(define-constant STATUS_VOTING u1)
(define-constant STATUS_APPROVED u2)
(define-constant STATUS_REJECTED u3)
(define-constant STATUS_IMPLEMENTED u4)

;; Voting thresholds
(define-constant MIN_APPROVAL_PERCENTAGE u51) ;; 51% required for approval
(define-constant MIN_QUORUM_PERCENTAGE u25)   ;; 25% of members must vote

;; ========================================
;; DATA VARIABLES
;; ========================================

;; Counter for policy IDs
(define-data-var policy-counter uint u0)

;; Total number of registered members
(define-data-var total-members uint u0)

;; Treasury balance for escrow funds
(define-data-var treasury-balance uint u0)

;; ========================================
;; DATA MAPS
;; ========================================

;; Policy storage
(define-map policies
    { policy-id: uint }
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        escrow-amount: uint,
        escrow-funded: bool,
        status: uint,
        votes-for: uint,
        votes-against: uint,
        voting-start-block: uint,
        voting-end-block: uint,
        created-at: uint
    }
)

;; Track member votes on policies
(define-map member-votes
    { policy-id: uint, voter: principal }
    { vote: bool }
)

;; Registered community members
(define-map members
    { member: principal }
    {
        registered-at: uint,
        is-active: bool,
        proposals-created: uint,
        votes-cast: uint
    }
)

;; Escrow deposits for policies
(define-map escrow-deposits
    { policy-id: uint }
    {
        depositor: principal,
        amount: uint,
        released: bool
    }
)

;; ========================================
;; PRIVATE FUNCTIONS
;; ========================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT_OWNER)
)

;; Check if principal is a registered member
(define-private (is-member (account principal))
    (match (map-get? members { member: account })
        member-data (get is-active member-data)
        false
    )
)

;; Calculate if quorum is met
(define-private (quorum-met (total-votes uint))
    (let (
        (members-count (var-get total-members))
        (required-votes (/ (* members-count MIN_QUORUM_PERCENTAGE) u100))
    )
        (>= total-votes required-votes)
    )
)

;; Calculate if policy is approved
(define-private (is-approved (votes-for uint) (votes-against uint))
    (let (
        (total-votes (+ votes-for votes-against))
    )
        (if (is-eq total-votes u0)
            false
            (>= (/ (* votes-for u100) total-votes) MIN_APPROVAL_PERCENTAGE)
        )
    )
)

;; ========================================
;; PUBLIC FUNCTIONS
;; ========================================

;; Register as a community member
(define-public (register-member)
    (let (
        (caller tx-sender)
    )
        (asserts! (is-none (map-get? members { member: caller })) ERR_ALREADY_MEMBER)
        (map-set members
            { member: caller }
            {
                registered-at: stacks-block-height,
                is-active: true,
                proposals-created: u0,
                votes-cast: u0
            }
        )
        (var-set total-members (+ (var-get total-members) u1))
        (ok true)
    )
)

;; Create a new policy proposal
(define-public (create-policy
    (title (string-ascii 100))
    (description (string-ascii 500))
    (escrow-amount uint)
    (voting-duration uint))
    (let (
        (caller tx-sender)
        (policy-id (+ (var-get policy-counter) u1))
        (member-data (unwrap! (map-get? members { member: caller }) ERR_NOT_MEMBER))
    )
        (asserts! (get is-active member-data) ERR_NOT_MEMBER)
        (asserts! (> escrow-amount u0) ERR_INVALID_AMOUNT)

        (map-set policies
            { policy-id: policy-id }
            {
                proposer: caller,
                title: title,
                description: description,
                escrow-amount: escrow-amount,
                escrow-funded: false,
                status: STATUS_DRAFT,
                votes-for: u0,
                votes-against: u0,
                voting-start-block: u0,
                voting-end-block: u0,
                created-at: stacks-block-height
            }
        )

        ;; Update member's proposal count
        (map-set members
            { member: caller }
            (merge member-data { proposals-created: (+ (get proposals-created member-data) u1) })
        )

        (var-set policy-counter policy-id)
        (ok policy-id)
    )
)

;; Fund policy escrow (locks funds until policy is implemented or rejected)
(define-public (fund-escrow (policy-id uint))
    (let (
        (policy (unwrap! (map-get? policies { policy-id: policy-id }) ERR_POLICY_NOT_FOUND))
        (escrow-amount (get escrow-amount policy))
        (caller tx-sender)
    )
        (asserts! (not (get escrow-funded policy)) ERR_ESCROW_ALREADY_FUNDED)
        (asserts! (is-eq (get status policy) STATUS_DRAFT) ERR_VOTING_ACTIVE)

        ;; Transfer STX to contract
        (try! (stx-transfer? escrow-amount caller (as-contract tx-sender)))

        ;; Record escrow deposit
        (map-set escrow-deposits
            { policy-id: policy-id }
            {
                depositor: caller,
                amount: escrow-amount,
                released: false
            }
        )

        ;; Update policy as funded
        (map-set policies
            { policy-id: policy-id }
            (merge policy { escrow-funded: true })
        )

        ;; Update treasury balance
        (var-set treasury-balance (+ (var-get treasury-balance) escrow-amount))

        (ok true)
    )
)

;; Start voting period for a policy
(define-public (start-voting (policy-id uint) (voting-duration uint))
    (let (
        (policy (unwrap! (map-get? policies { policy-id: policy-id }) ERR_POLICY_NOT_FOUND))
        (caller tx-sender)
    )
        (asserts! (is-eq caller (get proposer policy)) ERR_NOT_AUTHORIZED)
        (asserts! (get escrow-funded policy) ERR_INSUFFICIENT_ESCROW)
        (asserts! (is-eq (get status policy) STATUS_DRAFT) ERR_VOTING_ACTIVE)

        (map-set policies
            { policy-id: policy-id }
            (merge policy {
                status: STATUS_VOTING,
                voting-start-block: stacks-block-height,
                voting-end-block: (+ stacks-block-height voting-duration)
            })
        )
        (ok true)
    )
)

;; Cast vote on a policy
(define-public (vote (policy-id uint) (vote-for bool))
    (let (
        (policy (unwrap! (map-get? policies { policy-id: policy-id }) ERR_POLICY_NOT_FOUND))
        (caller tx-sender)
        (member-data (unwrap! (map-get? members { member: caller }) ERR_NOT_MEMBER))
    )
        (asserts! (get is-active member-data) ERR_NOT_MEMBER)
        (asserts! (is-eq (get status policy) STATUS_VOTING) ERR_VOTING_CLOSED)
        (asserts! (<= stacks-block-height (get voting-end-block policy)) ERR_VOTING_CLOSED)
        (asserts! (is-none (map-get? member-votes { policy-id: policy-id, voter: caller })) ERR_ALREADY_VOTED)

        ;; Record vote
        (map-set member-votes
            { policy-id: policy-id, voter: caller }
            { vote: vote-for }
        )

        ;; Update vote counts
        (map-set policies
            { policy-id: policy-id }
            (merge policy {
                votes-for: (if vote-for (+ (get votes-for policy) u1) (get votes-for policy)),
                votes-against: (if vote-for (get votes-against policy) (+ (get votes-against policy) u1))
            })
        )

        ;; Update member's vote count
        (map-set members
            { member: caller }
            (merge member-data { votes-cast: (+ (get votes-cast member-data) u1) })
        )

        (ok true)
    )
)

;; Finalize voting and determine outcome
(define-public (finalize-voting (policy-id uint))
    (let (
        (policy (unwrap! (map-get? policies { policy-id: policy-id }) ERR_POLICY_NOT_FOUND))
        (votes-for (get votes-for policy))
        (votes-against (get votes-against policy))
        (total-votes (+ votes-for votes-against))
    )
        (asserts! (is-eq (get status policy) STATUS_VOTING) ERR_VOTING_CLOSED)
        (asserts! (> stacks-block-height (get voting-end-block policy)) ERR_VOTING_ACTIVE)

        (let (
            (approved (and (quorum-met total-votes) (is-approved votes-for votes-against)))
            (new-status (if approved STATUS_APPROVED STATUS_REJECTED))
        )
            (map-set policies
                { policy-id: policy-id }
                (merge policy { status: new-status })
            )

            ;; If rejected, return escrow to depositor
            (if (not approved)
                (try! (release-escrow-internal policy-id))
                true
            )

            (ok new-status)
        )
    )
)

;; Internal function to release escrow
(define-private (release-escrow-internal (policy-id uint))
    (let (
        (escrow (unwrap! (map-get? escrow-deposits { policy-id: policy-id }) ERR_POLICY_NOT_FOUND))
        (amount (get amount escrow))
        (depositor (get depositor escrow))
    )
        (asserts! (not (get released escrow)) ERR_ESCROW_NOT_RELEASED)

        ;; Transfer STX back to depositor
        (try! (as-contract (stx-transfer? amount tx-sender depositor)))

        ;; Mark escrow as released
        (map-set escrow-deposits
            { policy-id: policy-id }
            (merge escrow { released: true })
        )

        ;; Update treasury balance
        (var-set treasury-balance (- (var-get treasury-balance) amount))

        (ok true)
    )
)

;; Mark policy as implemented and release escrow to implementer
(define-public (implement-policy (policy-id uint) (implementer principal))
    (let (
        (policy (unwrap! (map-get? policies { policy-id: policy-id }) ERR_POLICY_NOT_FOUND))
        (escrow (unwrap! (map-get? escrow-deposits { policy-id: policy-id }) ERR_POLICY_NOT_FOUND))
    )
        (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get status policy) STATUS_APPROVED) ERR_POLICY_NOT_APPROVED)
        (asserts! (not (get released escrow)) ERR_ESCROW_NOT_RELEASED)

        ;; Transfer escrow to implementer
        (try! (as-contract (stx-transfer? (get amount escrow) tx-sender implementer)))

        ;; Update policy status
        (map-set policies
            { policy-id: policy-id }
            (merge policy { status: STATUS_IMPLEMENTED })
        )

        ;; Mark escrow as released
        (map-set escrow-deposits
            { policy-id: policy-id }
            (merge escrow { released: true })
        )

        ;; Update treasury balance
        (var-set treasury-balance (- (var-get treasury-balance) (get amount escrow)))

        (ok true)
    )
)

;; Deactivate a member (admin only)
(define-public (deactivate-member (member-address principal))
    (let (
        (member-data (unwrap! (map-get? members { member: member-address }) ERR_NOT_MEMBER))
    )
        (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)

        (map-set members
            { member: member-address }
            (merge member-data { is-active: false })
        )
        (var-set total-members (- (var-get total-members) u1))
        (ok true)
    )
)

;; ========================================
;; READ-ONLY FUNCTIONS
;; ========================================

;; Get policy details
(define-read-only (get-policy (policy-id uint))
    (map-get? policies { policy-id: policy-id })
)

;; Get member details
(define-read-only (get-member (member-address principal))
    (map-get? members { member: member-address })
)

;; Check if an address has voted on a policy
(define-read-only (has-voted (policy-id uint) (voter principal))
    (is-some (map-get? member-votes { policy-id: policy-id, voter: voter }))
)

;; Get vote for a specific member on a policy
(define-read-only (get-vote (policy-id uint) (voter principal))
    (map-get? member-votes { policy-id: policy-id, voter: voter })
)

;; Get escrow details for a policy
(define-read-only (get-escrow (policy-id uint))
    (map-get? escrow-deposits { policy-id: policy-id })
)

;; Get total number of policies created
(define-read-only (get-policy-count)
    (var-get policy-counter)
)

;; Get total number of members
(define-read-only (get-total-members)
    (var-get total-members)
)

;; Get treasury balance
(define-read-only (get-treasury-balance)
    (var-get treasury-balance)
)

;; Check if voting is active for a policy
(define-read-only (is-voting-active (policy-id uint))
    (match (map-get? policies { policy-id: policy-id })
        policy (and
            (is-eq (get status policy) STATUS_VOTING)
            (<= stacks-block-height (get voting-end-block policy))
        )
        false
    )
)

;; Get voting results for a policy
(define-read-only (get-voting-results (policy-id uint))
    (match (map-get? policies { policy-id: policy-id })
        policy (ok {
            votes-for: (get votes-for policy),
            votes-against: (get votes-against policy),
            total-votes: (+ (get votes-for policy) (get votes-against policy)),
            status: (get status policy)
        })
        ERR_POLICY_NOT_FOUND
    )
)

;; Check if a member is active
(define-read-only (is-active-member (member-address principal))
    (is-member member-address)
)
