;; Entertainment Rights Management
;; Handles contract drafting, rights negotiation, IP protection, and dispute resolution

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-already-exists (err u104))

(define-map entertainment-contracts
    uint
    {
        contract-type: (string-ascii 50),
        party-a: principal,
        party-b: principal,
        attorney: principal,
        terms-summary: (string-ascii 300),
        creation-date: uint,
        status: (string-ascii 20)
    }
)

(define-map rights-negotiations
    { contract-id: uint, negotiation-id: uint }
    {
        rights-type: (string-ascii 100),
        proposed-terms: (string-ascii 300),
        proposer: principal,
        counterparty-response: (string-ascii 20),
        negotiation-date: uint
    }
)

(define-map intellectual-property
    uint
    {
        ip-type: (string-ascii 50),
        ip-title: (string-ascii 200),
        owner: principal,
        registration-number: (string-ascii 100),
        protection-status: (string-ascii 30),
        registration-date: uint
    }
)

(define-map dispute-records
    uint
    {
        contract-id: uint,
        dispute-type: (string-ascii 100),
        filed-by: principal,
        description: (string-ascii 300),
        resolution-status: (string-ascii 30),
        filing-date: uint
    }
)

(define-data-var contract-nonce uint u0)
(define-data-var ip-nonce uint u0)
(define-data-var dispute-nonce uint u0)

(define-read-only (get-contract (contract-id uint))
    (map-get? entertainment-contracts contract-id)
)

(define-read-only (get-negotiation (contract-id uint) (negotiation-id uint))
    (map-get? rights-negotiations { contract-id: contract-id, negotiation-id: negotiation-id })
)

(define-read-only (get-ip (ip-id uint))
    (map-get? intellectual-property ip-id)
)

(define-read-only (get-dispute (dispute-id uint))
    (map-get? dispute-records dispute-id)
)

(define-public (draft-contract
    (contract-type (string-ascii 50))
    (party-a principal)
    (party-b principal)
    (terms-summary (string-ascii 300)))
    (let
        (
            (contract-id (var-get contract-nonce))
        )
        (map-set entertainment-contracts
            contract-id
            {
                contract-type: contract-type,
                party-a: party-a,
                party-b: party-b,
                attorney: tx-sender,
                terms-summary: terms-summary,
                creation-date: stacks-block-height,
                status: "draft"
            }
        )
        (var-set contract-nonce (+ contract-id u1))
        (ok contract-id)
    )
)

(define-public (propose-rights-terms
    (contract-id uint)
    (negotiation-id uint)
    (rights-type (string-ascii 100))
    (proposed-terms (string-ascii 300)))
    (let
        (
            (contract (unwrap! (map-get? entertainment-contracts contract-id) err-not-found))
        )
        (asserts! (or (is-eq tx-sender (get party-a contract))
                      (is-eq tx-sender (get party-b contract))
                      (is-eq tx-sender (get attorney contract)))
                  err-unauthorized)
        (map-set rights-negotiations
            { contract-id: contract-id, negotiation-id: negotiation-id }
            {
                rights-type: rights-type,
                proposed-terms: proposed-terms,
                proposer: tx-sender,
                counterparty-response: "pending",
                negotiation-date: stacks-block-height
            }
        )
        (ok true)
    )
)

(define-public (respond-to-negotiation
    (contract-id uint)
    (negotiation-id uint)
    (response (string-ascii 20)))
    (let
        (
            (contract (unwrap! (map-get? entertainment-contracts contract-id) err-not-found))
            (negotiation (unwrap! (map-get? rights-negotiations { contract-id: contract-id, negotiation-id: negotiation-id }) err-not-found))
        )
        (asserts! (or (is-eq tx-sender (get party-a contract))
                      (is-eq tx-sender (get party-b contract)))
                  err-unauthorized)
        (asserts! (not (is-eq tx-sender (get proposer negotiation))) err-unauthorized)
        (ok (map-set rights-negotiations
            { contract-id: contract-id, negotiation-id: negotiation-id }
            (merge negotiation { counterparty-response: response })
        ))
    )
)

(define-public (register-ip
    (ip-type (string-ascii 50))
    (ip-title (string-ascii 200))
    (registration-number (string-ascii 100)))
    (let
        (
            (ip-id (var-get ip-nonce))
        )
        (map-set intellectual-property
            ip-id
            {
                ip-type: ip-type,
                ip-title: ip-title,
                owner: tx-sender,
                registration-number: registration-number,
                protection-status: "registered",
                registration-date: stacks-block-height
            }
        )
        (var-set ip-nonce (+ ip-id u1))
        (ok ip-id)
    )
)

(define-public (file-dispute
    (contract-id uint)
    (dispute-type (string-ascii 100))
    (description (string-ascii 300)))
    (let
        (
            (dispute-id (var-get dispute-nonce))
            (contract (unwrap! (map-get? entertainment-contracts contract-id) err-not-found))
        )
        (asserts! (or (is-eq tx-sender (get party-a contract))
                      (is-eq tx-sender (get party-b contract)))
                  err-unauthorized)
        (map-set dispute-records
            dispute-id
            {
                contract-id: contract-id,
                dispute-type: dispute-type,
                filed-by: tx-sender,
                description: description,
                resolution-status: "open",
                filing-date: stacks-block-height
            }
        )
        (var-set dispute-nonce (+ dispute-id u1))
        (ok dispute-id)
    )
)

(define-public (update-contract-status (contract-id uint) (new-status (string-ascii 20)))
    (let
        (
            (contract (unwrap! (map-get? entertainment-contracts contract-id) err-not-found))
        )
        (asserts! (is-eq (get attorney contract) tx-sender) err-unauthorized)
        (ok (map-set entertainment-contracts
            contract-id
            (merge contract { status: new-status })
        ))
    )
)

(define-public (update-dispute-status (dispute-id uint) (new-status (string-ascii 30)))
    (let
        (
            (dispute (unwrap! (map-get? dispute-records dispute-id) err-not-found))
            (contract (unwrap! (map-get? entertainment-contracts (get contract-id dispute)) err-not-found))
        )
        (asserts! (is-eq (get attorney contract) tx-sender) err-unauthorized)
        (ok (map-set dispute-records
            dispute-id
            (merge dispute { resolution-status: new-status })
        ))
    )
)


;; title: rights-management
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

