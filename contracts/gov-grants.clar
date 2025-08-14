;; gov-grants.clar
;; A contract for managing the lifecycle of government grants.
;; It allows authorized agencies to create grant programs, applicants to apply,
;; and a committee to review and approve grants for fund disbursement.

;; --- Constants and Data Structures ---

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-GRANT-NOT-FOUND (err u201))
(define-constant ERR-APPLICATION-NOT-FOUND (err u202))
(define-constant ERR-ALREADY-APPLIED (err u203))
(define-constant ERR-GRANT-NOT-ACTIVE (err u204))
(define-constant ERR-INSUFFICIENT-FUNDS (err u205))
(define-constant ERR-INVALID-STATUS (err u206))
(define-constant ERR-ALREADY-REVIEWED (err u207))
(define-constant ERR-INVALID-INPUT (err u208))
(define-constant ERR-INVALID-AMOUNT (err u209))

(define-map grant-programs uint {
  id: uint,
  title: (string-utf8 256),
  agency: principal,
  total-funding: uint,
  remaining-funding: uint,
  is-active: bool
})

(define-map applications {grant-id: uint, applicant: principal} {
  grant-id: uint,
  applicant: principal,
  proposal-hash: (buff 64),
  requested-amount: uint,
  status: (string-ascii 10)
})

(define-map review-committee principal bool)

(define-data-var grant-count uint u0)

;; --- Private Functions ---

(define-private (is-owner)
  (is-eq tx-sender CONTRACT-OWNER))

(define-private (is-committee-member (member principal))
  (default-to false (map-get? review-committee member)))

(define-private (get-next-grant-id)
  (let ((next-id (+ (var-get grant-count) u1)))
    (var-set grant-count next-id)
    next-id))

(define-private (is-valid-principal (p principal))
  (not (is-eq p 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)))

(define-private (is-valid-amount (amount uint))
  (and (> amount u0) (<= amount u1000000000000))) ;; Max 1 trillion microSTX

(define-private (is-valid-title (title (string-utf8 256)))
  (and (> (len title) u0) (<= (len title) u256)))

;; --- Public Functions ---

;; @desc Initializes the contract by setting the first committee member (the owner)
(define-public (initialize-committee)
  (begin
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)
    (map-set review-committee tx-sender true)
    (ok true)))

;; @desc Adds a new member to the review committee
;; @param member: The principal of the new committee member
(define-public (add-committee-member (member principal))
  (begin
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-principal member) ERR-INVALID-INPUT)
    (map-set review-committee member true)
    (ok true)))

;; @desc Creates a new grant program
;; @param title: The title of the grant program
;; @param total-funding: The total amount of STX allocated to this program
(define-public (create-grant-program (title (string-utf8 256)) (total-funding uint))
  (begin
    (asserts! (is-valid-title title) ERR-INVALID-INPUT)
    (asserts! (is-valid-amount total-funding) ERR-INVALID-AMOUNT)
    (asserts! (> (stx-get-balance tx-sender) total-funding) ERR-INSUFFICIENT-FUNDS)
    (let ((grant-id (get-next-grant-id)))
      (map-set grant-programs grant-id {
        id: grant-id,
        title: title,
        agency: tx-sender,
        total-funding: total-funding,
        remaining-funding: total-funding,
        is-active: true
      })
      (try! (stx-transfer? total-funding tx-sender (as-contract tx-sender)))
      (ok grant-id))))

;; @desc Submits an application for a grant
;; @param grant-id: The ID of the grant program to apply for
;; @param proposal-hash: A hash of the detailed proposal document
;; @param requested-amount: The amount of funding requested
(define-public (submit-application (grant-id uint) (proposal-hash (buff 64)) (requested-amount uint))
  (let ((grant (unwrap! (map-get? grant-programs grant-id) ERR-GRANT-NOT-FOUND))
        (app-key {grant-id: grant-id, applicant: tx-sender}))
    (asserts! (get is-active grant) ERR-GRANT-NOT-ACTIVE)
    (asserts! (is-valid-amount requested-amount) ERR-INVALID-AMOUNT)
    (asserts! (> (len proposal-hash) u0) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? applications app-key)) ERR-ALREADY-APPLIED)
    (map-set applications app-key {
      grant-id: grant-id,
      applicant: tx-sender,
      proposal-hash: proposal-hash,
      requested-amount: requested-amount,
      status: "pending"
    })
    (ok true)))

;; @desc Reviews a grant application
;; @param grant-id: The ID of the grant
;; @param applicant: The principal of the applicant
;; @param approve: A boolean to approve or reject the application
(define-public (review-application (grant-id uint) (applicant principal) (approve bool))
  (begin
    (asserts! (is-committee-member tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-principal applicant) ERR-INVALID-INPUT)
    (let ((app-key {grant-id: grant-id, applicant: applicant})
          (application (unwrap! (map-get? applications app-key) ERR-APPLICATION-NOT-FOUND)))
      (asserts! (is-eq (get status application) "pending") ERR-ALREADY-REVIEWED)
      (if approve
        (let ((grant (unwrap! (map-get? grant-programs grant-id) ERR-GRANT-NOT-FOUND))
              (requested-amount (get requested-amount application)))
          (asserts! (>= (get remaining-funding grant) requested-amount) ERR-INSUFFICIENT-FUNDS)
          (map-set applications app-key (merge application { status: "approved" }))
          (map-set grant-programs grant-id (merge grant { remaining-funding: (- (get remaining-funding grant) requested-amount) }))
          (try! (as-contract (stx-transfer? requested-amount tx-sender applicant)))
          (ok "Application approved and funds disbursed."))
        (begin
          (map-set applications app-key (merge application { status: "rejected" }))
          (ok "Application rejected."))))))

;; --- Read-Only Functions ---

;; @desc Retrieves details of a specific grant program
;; @param grant-id: The ID of the grant program
(define-read-only (get-grant-details (grant-id uint))
  (map-get? grant-programs grant-id))

;; @desc Retrieves details of a specific application
;; @param grant-id: The ID of the grant
;; @param applicant: The principal of the applicant
(define-read-only (get-application-details (grant-id uint) (applicant principal))
  (map-get? applications {grant-id: grant-id, applicant: applicant}))

;; @desc Checks if a principal is a committee member
;; @param member: The principal to check
(define-read-only (is-committee-member-query (member principal))
  (is-committee-member member))

;; @desc Gets the current grant count
(define-read-only (get-grant-count)
  (var-get grant-count))