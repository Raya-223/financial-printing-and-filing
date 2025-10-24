;; title: document-manager
;; version: 1.0.0
;; summary: Financial printing and filing document platform
;; description: Manages document typesetting, proofreading coordination, electronic filing, and distribution for financial printing

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))

(define-data-var document-nonce uint u0)

(define-map documents
  { document-id: uint }
  {
    client: principal,
    document-type: (string-ascii 50),
    status: (string-ascii 20),
    typesetting-complete: bool,
    proofread-complete: bool,
    filed: bool,
    distributed: bool,
    created-at: uint
  }
)

(define-map proofreaders
  { proofreader: principal }
  { active: bool, documents-reviewed: uint }
)

(define-map filing-records
  { document-id: uint }
  {
    filing-authority: (string-ascii 50),
    filing-timestamp: uint,
    confirmation-id: (string-ascii 100)
  }
)

(define-public (create-document (client principal) (doc-type (string-ascii 50)))
  (let
    (
      (doc-id (+ (var-get document-nonce) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set documents
      { document-id: doc-id }
      {
        client: client,
        document-type: doc-type,
        status: "pending",
        typesetting-complete: false,
        proofread-complete: false,
        filed: false,
        distributed: false,
        created-at: stacks-block-height
      }
    )
    (var-set document-nonce doc-id)
    (ok doc-id)
  )
)

(define-public (complete-typesetting (document-id uint))
  (let
    (
      (doc (unwrap! (map-get? documents { document-id: document-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set documents
      { document-id: document-id }
      (merge doc {
        typesetting-complete: true,
        status: "typeset"
      })
    )
    (ok true)
  )
)

(define-public (register-proofreader (proofreader principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set proofreaders
      { proofreader: proofreader }
      { active: true, documents-reviewed: u0 }
    )
    (ok true)
  )
)

(define-public (complete-proofreading (document-id uint))
  (let
    (
      (doc (unwrap! (map-get? documents { document-id: document-id }) err-not-found))
      (proofreader-data (unwrap! (map-get? proofreaders { proofreader: tx-sender }) err-unauthorized))
    )
    (asserts! (get active proofreader-data) err-unauthorized)
    (asserts! (get typesetting-complete doc) err-invalid-status)
    (map-set documents
      { document-id: document-id }
      (merge doc {
        proofread-complete: true,
        status: "proofread"
      })
    )
    (map-set proofreaders
      { proofreader: tx-sender }
      (merge proofreader-data { documents-reviewed: (+ (get documents-reviewed proofreader-data) u1) })
    )
    (ok true)
  )
)

(define-public (file-document (document-id uint) (authority (string-ascii 50)) (confirmation (string-ascii 100)))
  (let
    (
      (doc (unwrap! (map-get? documents { document-id: document-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get proofread-complete doc) err-invalid-status)
    (map-set documents
      { document-id: document-id }
      (merge doc {
        filed: true,
        status: "filed"
      })
    )
    (map-set filing-records
      { document-id: document-id }
      {
        filing-authority: authority,
        filing-timestamp: stacks-block-height,
        confirmation-id: confirmation
      }
    )
    (ok true)
  )
)

(define-public (distribute-document (document-id uint))
  (let
    (
      (doc (unwrap! (map-get? documents { document-id: document-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get filed doc) err-invalid-status)
    (map-set documents
      { document-id: document-id }
      (merge doc {
        distributed: true,
        status: "distributed"
      })
    )
    (ok true)
  )
)

(define-read-only (get-document (document-id uint))
  (ok (map-get? documents { document-id: document-id }))
)

(define-read-only (get-filing-record (document-id uint))
  (ok (map-get? filing-records { document-id: document-id }))
)

(define-read-only (get-proofreader (proofreader principal))
  (ok (map-get? proofreaders { proofreader: proofreader }))
)
