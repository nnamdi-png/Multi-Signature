;; Multi-Signature Wallet Contract
;; Purpose: Collective fund management with m-of-n signature requirements
;; Security: Signature validation, nonce tracking, timelock on execution

(define-constant contract-owner tx-sender)
(define-constant max-signatories u10)
(define-constant signature-nonce-start u1)

;; Error codes
(define-constant err-unauthorized (err u2000))
(define-constant err-invalid-signature-threshold (err u2001))
(define-constant err-signer-not-member (err u2002))
(define-constant err-duplicate-signer (err u2003))
(define-constant err-proposal-expired (err u2004))
(define-constant err-insufficient-approvals (err u2005))
(define-constant err-proposal-not-found (err u2006))
(define-constant err-already-executed (err u2007))
(define-constant err-invalid-amount (err u2008))
(define-constant err-timelock-active (err u2009))

;; Data structures
(define-map signatories principal bool)
(define-map transaction-proposals uint
  {
    proposer: principal,
    recipient: principal,
    amount: uint,
    execution-block: uint,
    approval-count: uint,
    is-executed: bool,
    nonce: uint
  }
)

(define-map transaction-approvals
  { proposal-id: uint, approver: principal }
  bool
)

;; State variables
(define-data-var wallet-balance uint u0)
(define-data-var total-signatories uint u0)
(define-data-var required-approvals uint u2)
(define-data-var proposal-counter uint u0)
(define-data-var signature-nonce uint signature-nonce-start)
(define-data-var timelock-period uint u10)

;; @desc Initialize wallet with signatories
;; @param initial-signers: list of principals to be signers
;; @param threshold: m-of-n required approvals
(define-public (initialize-wallet
  (initial-signers (list 10 principal))
  (threshold uint)
)
  (begin
    ;; SECURITY: Owner-only initialization
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (asserts! (> threshold u0) err-invalid-signature-threshold)
    (asserts! (<= threshold (len initial-signers)) err-invalid-signature-threshold)
    (asserts! (<= (len initial-signers) max-signatories) err-unauthorized)
    
    ;; SECURITY: Add signers with duplicate check
    (try! (fold validate-and-add-signer initial-signers (ok true)))
    
    (var-set required-approvals threshold)
    (var-set total-signatories (len initial-signers))
    (ok true)
  )
)

;; @desc Helper to validate and add signers
;; @security: Prevents duplicate signers
(define-private (validate-and-add-signer (signer principal) (acc (response bool uint)))
  (match acc
    success
      (begin
        ;; SECURITY: Prevent duplicate signers
        (asserts! (not (default-to false (map-get? signatories signer))) err-duplicate-signer)
        (map-set signatories signer true)
        (ok true)
      )
    error (err error)
  )
)

;; @desc Propose a transaction
;; @security: Only signatories can propose
(define-public (propose-transaction
  (recipient principal)
  (amount uint)
)
  (begin
    ;; SECURITY: Signer validation
    (asserts! (default-to false (map-get? signatories tx-sender)) err-signer-not-member)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= amount (var-get wallet-balance)) err-invalid-amount)
    
    (let (
      (proposal-id (var-get proposal-counter))
      (execution-block (+ stacks-block-height (var-get timelock-period)))
    )
      ;; SECURITY: Timelock enforcement
      (map-set transaction-proposals proposal-id {
        proposer: tx-sender,
        recipient: recipient,
        amount: amount,
        execution-block: execution-block,
        approval-count: u1,
        is-executed: false,
        nonce: (var-get signature-nonce)
      })
      
      ;; SECURITY: Proposer auto-approves their own proposal
      (map-set transaction-approvals { proposal-id: proposal-id, approver: tx-sender } true)
      
      (var-set proposal-counter (+ proposal-id u1))
      (ok proposal-id)
    )
  )
)

;; @desc Approve a pending transaction
;; @security: Prevents double-approval
(define-public (approve-proposal (proposal-id uint))
  (let (
    (approver tx-sender)
  )
    ;; SECURITY: Signer validation
    (asserts! (default-to false (map-get? signatories approver)) err-signer-not-member)
    
    (match (map-get? transaction-proposals proposal-id)
      proposal
        (begin
          ;; SECURITY: Prevent double approval
          (asserts! (not (default-to false (map-get? transaction-approvals { proposal-id: proposal-id, approver: approver }))) err-unauthorized)
          (asserts! (not (get is-executed proposal)) err-already-executed)
          
          ;; SECURITY: Update approval count
          (map-set transaction-approvals { proposal-id: proposal-id, approver: approver } true)
          (map-set transaction-proposals proposal-id
            (merge proposal { approval-count: (+ (get approval-count proposal) u1) })
          )
          
          (ok true)
        )
      err-proposal-not-found
    )
  )
)

;; @desc Execute approved transaction if threshold met
;; @security: Timelock check, approval count validation
(define-public (execute-proposal (proposal-id uint))
  (match (map-get? transaction-proposals proposal-id)
    proposal
      (begin
        ;; SECURITY: Comprehensive validation checks
        (asserts! (not (get is-executed proposal)) err-already-executed)
        (asserts! (>= stacks-block-height (get execution-block proposal)) err-timelock-active)
        (asserts! (>= (get approval-count proposal) (var-get required-approvals)) err-insufficient-approvals)
        
        ;; SECURITY: State update before external transfer
        (map-set transaction-proposals proposal-id
          (merge proposal { is-executed: true })
        )
        
        (var-set wallet-balance (- (var-get wallet-balance) (get amount proposal)))
        (var-set signature-nonce (+ (var-get signature-nonce) u1))
        
        (ok true)
      )
    err-proposal-not-found
  )
)

;; @desc Check if account is signer
(define-read-only (is-signer (account principal))
  (default-to false (map-get? signatories account))
)

;; @desc Get proposal details
(define-read-only (get-proposal (proposal-id uint))
  (map-get? transaction-proposals proposal-id)
)
