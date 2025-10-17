;; Cambist - Quadratic Voting Platform
;; A decentralized quadratic voting system for fair and democratic decision-making
;; Version: 1.0.0

;; ============================================================================
;; CONSTANTS & ERROR CODES
;; ============================================================================

;; Contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_POLL_NOT_FOUND (err u101))
(define-constant ERR_POLL_ENDED (err u102))
(define-constant ERR_POLL_NOT_ENDED (err u103))
(define-constant ERR_ALREADY_VOTED (err u104))
(define-constant ERR_INVALID_OPTION (err u105))
(define-constant ERR_INSUFFICIENT_CREDITS (err u106))
(define-constant ERR_POLL_ACTIVE (err u107))
(define-constant ERR_INVALID_DURATION (err u108))
(define-constant ERR_INVALID_CREDITS (err u109))
(define-constant ERR_NO_OPTIONS (err u110))
(define-constant ERR_TOO_MANY_OPTIONS (err u111))
(define-constant ERR_POLL_NOT_ACTIVE (err u112))
(define-constant ERR_TRANSFER_FAILED (err u113))
(define-constant ERR_INVALID_AMOUNT (err u114))

;; Configuration constants
(define-constant MAX_OPTIONS u20)
(define-constant MIN_POLL_DURATION u144) ;; ~1 day in blocks
(define-constant MAX_POLL_DURATION u52560) ;; ~365 days in blocks

;; ============================================================================
;; DATA VARIABLES
;; ============================================================================

;; Global state
(define-data-var poll-nonce uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% (basis points)
(define-data-var platform-treasury uint u0)

;; ============================================================================
;; DATA MAPS
;; ============================================================================

;; Poll structure
(define-map polls
    uint ;; poll-id
    {
        creator: principal,
        title: (string-ascii 256),
        description: (string-utf8 1024),
        start-block: uint,
        end-block: uint,
        total-credits-allocated: uint,
        option-count: uint,
        status: (string-ascii 10), ;; "active", "ended", "cancelled"
        result-finalized: bool,
        winning-option: (optional uint)
    }
)

;; Poll options
(define-map poll-options
    {poll-id: uint, option-id: uint}
    {
        description: (string-utf8 256),
        vote-count: uint,
        credit-count: uint
    }
)

;; User votes - tracks votes per user per poll
(define-map user-votes
    {user: principal, poll-id: uint}
    {
        total-credits-used: uint,
        voted: bool
    }
)

;; Detailed vote allocation per option
(define-map vote-allocations
    {user: principal, poll-id: uint, option-id: uint}
    uint ;; credits allocated
)

;; User credit balances
(define-map user-credits
    principal
    uint
)

;; Poll participation tracking
(define-map poll-participants
    {poll-id: uint, user: principal}
    bool
)

;; ============================================================================
;; SIMPLE SQUARE ROOT APPROXIMATION (No recursion)
;; ============================================================================
;; Pre-computed lookup for common values to avoid recursion
;; For values not in lookup, use simple approximation

(define-read-only (get-sqrt-approx (n uint))
    (if (<= n u1) n
    (if (<= n u4) u2
    (if (<= n u9) u3
    (if (<= n u16) u4
    (if (<= n u25) u5
    (if (<= n u36) u6
    (if (<= n u49) u7
    (if (<= n u64) u8
    (if (<= n u81) u9
    (if (<= n u100) u10
    (if (<= n u121) u11
    (if (<= n u144) u12
    (if (<= n u169) u13
    (if (<= n u196) u14
    (if (<= n u225) u15
    (if (<= n u256) u16
    (if (<= n u289) u17
    (if (<= n u324) u18
    (if (<= n u361) u19
    (if (<= n u400) u20
    (if (<= n u625) u25
    (if (<= n u900) u30
    (if (<= n u1600) u40
    (if (<= n u2500) u50
    (if (<= n u3600) u60
    (if (<= n u4900) u70
    (if (<= n u6400) u80
    (if (<= n u8100) u90
    (if (<= n u10000) u100
    ;; For larger values, use division-based approximation
    (/ n u100)
    )))))))))))))))))))))))))))))
)

;; ============================================================================
;; READ-ONLY FUNCTIONS
;; ============================================================================

;; Get poll details
(define-read-only (get-poll (poll-id uint))
    (ok (unwrap! (map-get? polls poll-id) ERR_POLL_NOT_FOUND))
)

;; Get poll option details
(define-read-only (get-poll-option (poll-id uint) (option-id uint))
    (ok (unwrap! (map-get? poll-options {poll-id: poll-id, option-id: option-id}) ERR_INVALID_OPTION))
)

;; Get user vote info for a poll
(define-read-only (get-user-vote (user principal) (poll-id uint))
    (ok (map-get? user-votes {user: user, poll-id: poll-id}))
)

;; Get user's vote allocation for specific option
(define-read-only (get-vote-allocation (user principal) (poll-id uint) (option-id uint))
    (ok (map-get? vote-allocations {user: user, poll-id: poll-id, option-id: option-id}))
)

;; Check if user has voted
(define-read-only (has-user-voted (user principal) (poll-id uint))
    (match (map-get? user-votes {user: user, poll-id: poll-id})
        vote-data (ok (get voted vote-data))
        (ok false)
    )
)

;; Get current poll nonce
(define-read-only (get-poll-nonce)
    (ok (var-get poll-nonce))
)

;; Get platform treasury balance
(define-read-only (get-platform-treasury)
    (ok (var-get platform-treasury))
)

;; Get user credit balance
(define-read-only (get-user-credits (user principal))
    (ok (default-to u0 (map-get? user-credits user)))
)

;; Calculate required credits for desired votes (votes^2)
(define-read-only (calculate-credits-needed (votes uint))
    (ok (* votes votes))
)

;; Calculate approximate votes from credits using lookup table
(define-read-only (calculate-votes-from-credits (credits uint))
    (ok (get-sqrt-approx credits))
)

;; ============================================================================
;; PUBLIC FUNCTIONS - CREDIT MANAGEMENT
;; ============================================================================

;; Purchase voting credits (1 STX = 1 credit for simplicity)
(define-public (purchase-credits (amount uint))
    (let
        (
            (sender tx-sender)
            (current-balance (default-to u0 (map-get? user-credits sender)))
            (fee (/ (* amount (var-get platform-fee-percentage)) u10000))
            (credits-to-add (- amount fee))
        )
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        
        ;; Transfer STX from user to contract
        (try! (stx-transfer? amount sender (as-contract tx-sender)))
        
        ;; Update treasury with fee
        (var-set platform-treasury (+ (var-get platform-treasury) fee))
        
        ;; Add credits to user balance
        (map-set user-credits sender (+ current-balance credits-to-add))
        
        (ok {credits-purchased: credits-to-add, fee-paid: fee})
    )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - POLL MANAGEMENT
;; ============================================================================

;; Create a new poll
(define-public (create-poll 
    (title (string-ascii 256))
    (description (string-utf8 1024))
    (duration uint)
    (options (list 20 (string-utf8 256)))
)
            (let
        (
            (poll-id (var-get poll-nonce))
            (option-count (len options))
            (current-height stacks-block-height)
            (end-block (+ stacks-block-height duration))
        )
        ;; Validations
        (asserts! (and (>= duration MIN_POLL_DURATION) (<= duration MAX_POLL_DURATION)) 
            ERR_INVALID_DURATION)
        (asserts! (> option-count u0) ERR_NO_OPTIONS)
        (asserts! (<= option-count MAX_OPTIONS) ERR_TOO_MANY_OPTIONS)
        
        ;; Create poll
        (map-set polls poll-id {
            creator: tx-sender,
            title: title,
            description: description,
            start-block: current-height,
            end-block: end-block,
            total-credits-allocated: u0,
            option-count: option-count,
            status: "active",
            result-finalized: false,
            winning-option: none
        })
        
        ;; Initialize options using fold
        (fold init-single-option options {poll-id: poll-id, index: u0})
        
        ;; Increment nonce
        (var-set poll-nonce (+ poll-id u1))
        
        (ok poll-id)
    )
)

;; Helper function to initialize a single option
(define-private (init-single-option 
    (option (string-utf8 256))
    (state {poll-id: uint, index: uint})
)
    (begin
        (map-set poll-options 
            {poll-id: (get poll-id state), option-id: (get index state)}
            {
                description: option,
                vote-count: u0,
                credit-count: u0
            }
        )
        {poll-id: (get poll-id state), index: (+ (get index state) u1)}
    )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - VOTING
;; ============================================================================

;; Cast vote using quadratic voting mechanism
;; vote-distribution: list of tuples (option-id, credits-to-allocate)
(define-public (cast-vote 
    (poll-id uint)
    (vote-distribution (list 20 {option-id: uint, credits: uint}))
)
    (let
        (
            (sender tx-sender)
            (poll-data (unwrap! (map-get? polls poll-id) ERR_POLL_NOT_FOUND))
            (user-balance (default-to u0 (map-get? user-credits sender)))
            (user-vote-data (default-to 
                {total-credits-used: u0, voted: false} 
                (map-get? user-votes {user: sender, poll-id: poll-id})
            ))
            (total-credits-needed (fold sum-credits vote-distribution u0))
        )
        ;; Validations
        (asserts! (is-eq (get status poll-data) "active") ERR_POLL_NOT_ACTIVE)
        (asserts! (>= stacks-block-height (get start-block poll-data)) ERR_POLL_NOT_ACTIVE)
        (asserts! (< stacks-block-height (get end-block poll-data)) ERR_POLL_ENDED)
        (asserts! (not (get voted user-vote-data)) ERR_ALREADY_VOTED)
        (asserts! (>= user-balance total-credits-needed) ERR_INSUFFICIENT_CREDITS)
        
        ;; Process vote distribution using fold
        (fold process-single-vote vote-distribution {poll-id: poll-id, user: sender, success: true})
        
        ;; Deduct credits from user
        (map-set user-credits sender (- user-balance total-credits-needed))
        
        ;; Mark user as voted
        (map-set user-votes {user: sender, poll-id: poll-id} {
            total-credits-used: total-credits-needed,
            voted: true
        })
        
        ;; Track participation
        (map-set poll-participants {poll-id: poll-id, user: sender} true)
        
        ;; Update poll total credits
        (map-set polls poll-id 
            (merge poll-data {total-credits-allocated: (+ (get total-credits-allocated poll-data) total-credits-needed)}))
        
        (ok total-credits-needed)
    )
)

;; Helper to sum credits in vote distribution
(define-private (sum-credits 
    (allocation {option-id: uint, credits: uint})
    (sum uint)
)
    (+ sum (get credits allocation))
)

;; Process a single vote allocation
(define-private (process-single-vote
    (allocation {option-id: uint, credits: uint})
    (state {poll-id: uint, user: principal, success: bool})
)
    (let
        (
            (poll-id (get poll-id state))
            (user (get user state))
            (option-id (get option-id allocation))
            (credits (get credits allocation))
            (votes (get-sqrt-approx credits))
        )
        (match (map-get? poll-options {poll-id: poll-id, option-id: option-id})
            option-data (begin
                ;; Update option data
                (map-set poll-options {poll-id: poll-id, option-id: option-id}
                    (merge option-data {
                        vote-count: (+ (get vote-count option-data) votes),
                        credit-count: (+ (get credit-count option-data) credits)
                    })
                )
                ;; Record user's allocation
                (map-set vote-allocations {user: user, poll-id: poll-id, option-id: option-id} credits)
                state
            )
            state
        )
    )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - RESULTS & FINALIZATION
;; ============================================================================

;; Finalize poll and determine winner
(define-public (finalize-poll (poll-id uint))
    (let
        (
            (poll-data (unwrap! (map-get? polls poll-id) ERR_POLL_NOT_FOUND))
            (option-count (get option-count poll-data))
        )
        (asserts! (>= stacks-block-height (get end-block poll-data)) ERR_POLL_NOT_ENDED)
        (asserts! (not (get result-finalized poll-data)) ERR_POLL_ENDED)
        
        ;; Find winner by checking all options
        (let
            (
                (result (fold check-option-winner 
                    (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19)
                    {poll-id: poll-id, max-votes: u0, winner: none, option-count: option-count}))
                (winning-option (get winner result))
            )
            (map-set polls poll-id 
                (merge poll-data {
                    result-finalized: true,
                    winning-option: winning-option,
                    status: "ended"
                })
            )
            (ok winning-option)
        )
    )
)

;; Check if current option is the winner
(define-private (check-option-winner
    (option-id uint)
    (state {poll-id: uint, max-votes: uint, winner: (optional uint), option-count: uint})
)
    (if (>= option-id (get option-count state))
        state
        (match (map-get? poll-options {poll-id: (get poll-id state), option-id: option-id})
            option-data
                (if (> (get vote-count option-data) (get max-votes state))
                    {
                        poll-id: (get poll-id state),
                        max-votes: (get vote-count option-data),
                        winner: (some option-id),
                        option-count: (get option-count state)
                    }
                    state
                )
            state
        )
    )
)

;; ============================================================================
;; ADMIN FUNCTIONS
;; ============================================================================

;; Update platform fee (only owner)
(define-public (set-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= new-fee u1000) ERR_INVALID_AMOUNT) ;; Max 10%
        (var-set platform-fee-percentage new-fee)
        (ok true)
    )
)

;; Withdraw platform fees (only owner)
(define-public (withdraw-treasury (amount uint))
    (let
        (
            (treasury-balance (var-get platform-treasury))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= amount treasury-balance) ERR_INSUFFICIENT_CREDITS)
        
        (try! (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER)))
        (var-set platform-treasury (- treasury-balance amount))
        (ok true)
    )
)

;; Emergency cancel poll (only creator or owner)
(define-public (cancel-poll (poll-id uint))
    (let
        (
            (poll-data (unwrap! (map-get? polls poll-id) ERR_POLL_NOT_FOUND))
        )
        (asserts! (or 
            (is-eq tx-sender (get creator poll-data))
            (is-eq tx-sender CONTRACT_OWNER)
        ) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status poll-data) "active") ERR_POLL_ENDED)
        
        (map-set polls poll-id (merge poll-data {status: "cancelled"}))
        (ok true)
    )
)