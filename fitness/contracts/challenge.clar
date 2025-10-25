;; Fitness Challenge Pot Smart Contract
;; A decentralized fitness challenge platform where participants stake STX and winners split the pot

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-challenge-active (err u105))
(define-constant err-challenge-ended (err u106))
(define-constant err-already-joined (err u107))
(define-constant err-not-participant (err u108))
(define-constant err-already-verified (err u109))
(define-constant err-insufficient-balance (err u110))
(define-constant err-no-winners (err u111))
(define-constant err-already-distributed (err u112))

;; Data Variables
(define-data-var challenge-nonce uint u0)

;; Data Maps
(define-map challenges
    uint
    {
        creator: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        stake-amount: uint,
        start-block: uint,
        end-block: uint,
        total-pot: uint,
        participant-count: uint,
        winner-count: uint,
        is-active: bool,
        is-distributed: bool
    }
)

(define-map participants
    {challenge-id: uint, participant: principal}
    {
        stake-paid: uint,
        joined-block: uint,
        completion-verified: bool,
        is-winner: bool
    }
)

(define-map verifiers
    {challenge-id: uint, verifier: principal}
    {is-authorized: bool}
)

;; Read-only functions
(define-read-only (get-challenge (challenge-id uint))
    (map-get? challenges challenge-id)
)

(define-read-only (get-participant (challenge-id uint) (participant principal))
    (map-get? participants {challenge-id: challenge-id, participant: participant})
)

(define-read-only (is-verifier (challenge-id uint) (verifier principal))
    (default-to false 
        (get is-authorized 
            (map-get? verifiers {challenge-id: challenge-id, verifier: verifier})))
)

(define-read-only (get-challenge-nonce)
    (var-get challenge-nonce)
)

(define-read-only (calculate-winner-share (challenge-id uint))
    (match (get-challenge challenge-id)
        challenge
        (if (> (get winner-count challenge) u0)
            (ok (/ (get total-pot challenge) (get winner-count challenge)))
            (err err-no-winners))
        (err err-not-found))
)

;; Public functions
(define-public (create-challenge 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (stake-amount uint)
    (duration-blocks uint))
    (let
        (
            (challenge-id (var-get challenge-nonce))
            (start-block block-height)
            (end-block (+ block-height duration-blocks))
        )
        (asserts! (> stake-amount u0) err-invalid-amount)
        (asserts! (> duration-blocks u0) err-invalid-amount)
        
        (map-set challenges challenge-id
            {
                creator: tx-sender,
                title: title,
                description: description,
                stake-amount: stake-amount,
                start-block: start-block,
                end-block: end-block,
                total-pot: u0,
                participant-count: u0,
                winner-count: u0,
                is-active: true,
                is-distributed: false
            }
        )
        
        ;; Creator is automatically a verifier
        (map-set verifiers 
            {challenge-id: challenge-id, verifier: tx-sender}
            {is-authorized: true}
        )
        
        (var-set challenge-nonce (+ challenge-id u1))
        (ok challenge-id)
    )
)

(define-public (join-challenge (challenge-id uint))
    (let
        (
            (challenge (unwrap! (get-challenge challenge-id) err-not-found))
            (stake (get stake-amount challenge))
        )
        (asserts! (get is-active challenge) err-challenge-ended)
        (asserts! (< block-height (get end-block challenge)) err-challenge-ended)
        (asserts! (is-none (get-participant challenge-id tx-sender)) err-already-joined)
        
        ;; Transfer stake to contract
        (try! (stx-transfer? stake tx-sender (as-contract tx-sender)))
        
        ;; Add participant
        (map-set participants
            {challenge-id: challenge-id, participant: tx-sender}
            {
                stake-paid: stake,
                joined-block: block-height,
                completion-verified: false,
                is-winner: false
            }
        )
        
        ;; Update challenge totals
        (map-set challenges challenge-id
            (merge challenge
                {
                    total-pot: (+ (get total-pot challenge) stake),
                    participant-count: (+ (get participant-count challenge) u1)
                }
            )
        )
        
        (ok true)
    )
)

(define-public (add-verifier (challenge-id uint) (verifier principal))
    (let
        (
            (challenge (unwrap! (get-challenge challenge-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get creator challenge)) err-unauthorized)
        (asserts! (get is-active challenge) err-challenge-ended)
        
        (ok (map-set verifiers
            {challenge-id: challenge-id, verifier: verifier}
            {is-authorized: true}))
    )
)

(define-public (verify-completion (challenge-id uint) (participant principal))
    (let
        (
            (challenge (unwrap! (get-challenge challenge-id) err-not-found))
            (participant-data (unwrap! (get-participant challenge-id participant) err-not-participant))
        )
        (asserts! (is-verifier challenge-id tx-sender) err-unauthorized)
        (asserts! (>= block-height (get end-block challenge)) err-challenge-active)
        (asserts! (not (get completion-verified participant-data)) err-already-verified)
        
        ;; Mark as verified winner
        (map-set participants
            {challenge-id: challenge-id, participant: participant}
            (merge participant-data
                {
                    completion-verified: true,
                    is-winner: true
                }
            )
        )
        
        ;; Update winner count
        (map-set challenges challenge-id
            (merge challenge
                {winner-count: (+ (get winner-count challenge) u1)}
            )
        )
        
        (ok true)
    )
)

(define-public (claim-winnings (challenge-id uint))
    (let
        (
            (challenge (unwrap! (get-challenge challenge-id) err-not-found))
            (participant-data (unwrap! (get-participant challenge-id tx-sender) err-not-participant))
            (winner-share (unwrap! (calculate-winner-share challenge-id) err-no-winners))
        )
        (asserts! (>= block-height (get end-block challenge)) err-challenge-active)
        (asserts! (get is-winner participant-data) err-unauthorized)
        (asserts! (not (get is-distributed challenge)) err-already-distributed)
        
        ;; Transfer winnings from contract to winner
        (try! (as-contract (stx-transfer? winner-share tx-sender tx-sender)))
        
        (ok winner-share)
    )
)

(define-public (close-challenge (challenge-id uint))
    (let
        (
            (challenge (unwrap! (get-challenge challenge-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get creator challenge)) err-unauthorized)
        (asserts! (>= block-height (get end-block challenge)) err-challenge-active)
        
        (ok (map-set challenges challenge-id
            (merge challenge {is-active: false})))
    )
)

(define-public (refund-participant (challenge-id uint))
    (let
        (
            (challenge (unwrap! (get-challenge challenge-id) err-not-found))
            (participant-data (unwrap! (get-participant challenge-id tx-sender) err-not-participant))
        )
        ;; Allow refund if challenge creator cancels before end or if no winners declared
        (asserts! (or 
            (and (is-eq tx-sender (get creator challenge)) (< block-height (get end-block challenge)))
            (and (>= block-height (get end-block challenge)) (is-eq (get winner-count challenge) u0)))
            err-unauthorized)
        (asserts! (not (get is-winner participant-data)) err-unauthorized)
        
        (let ((refund-amount (get stake-paid participant-data)))
            ;; Transfer refund from contract
            (try! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)))
            
            ;; Update challenge pot
            (map-set challenges challenge-id
                (merge challenge
                    {
                        total-pot: (- (get total-pot challenge) refund-amount),
                        participant-count: (- (get participant-count challenge) u1)
                    }
                )
            )
            
            ;; Remove participant
            (ok (map-delete participants {challenge-id: challenge-id, participant: tx-sender}))
        )
    )
)

(define-public (emergency-withdraw (challenge-id uint))
    (let
        (
            (challenge (unwrap! (get-challenge challenge-id) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> (+ block-height u144000) (get end-block challenge)) err-challenge-active)
        
        ;; Allow owner to withdraw unclaimed funds after ~100 days
        (try! (as-contract (stx-transfer? (get total-pot challenge) tx-sender contract-owner)))
        
        (ok true)
    )
)