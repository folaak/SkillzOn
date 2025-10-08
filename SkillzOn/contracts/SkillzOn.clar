;; SkillzOn Smart Contract
;; A decentralized professional certification and credential system

;; Contract constants
(define-constant PLATFORM_ADMIN tx-sender)
(define-constant ERR_ACCESS_DENIED (err u100))
(define-constant ERR_CERTIFICATION_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_ENROLLED (err u102))
(define-constant ERR_INVALID_MILESTONE (err u103))
(define-constant ERR_INSUFFICIENT_STAKE (err u104))
(define-constant ERR_CREDENTIAL_ISSUED (err u105))
(define-constant ERR_NOT_CERTIFIED (err u106))
(define-constant ERR_INVALID_REQUIREMENTS (err u107))

;; Data variables
(define-data-var certification-counter uint u0)
(define-data-var total-credentials-issued uint u0)

;; Certification structure
(define-map certifications
  { certification-id: uint }
  {
    issuer: principal,
    course-title: (string-ascii 100),
    syllabus: (string-ascii 500),
    required-milestones: uint,
    credential-fee: uint,
    specialization: (string-ascii 50),
    launched-at: uint,
    is-open: bool
  }
)

;; Student enrollment tracking
(define-map student-enrollments
  { student: principal, certification-id: uint }
  {
    milestones-achieved: uint,
    certified: bool,
    certified-at: (optional uint),
    credential-minted: bool
  }
)

;; Specialization tracking
(define-map specialization-index
  { specialization: (string-ascii 50) }
  { certification-count: uint }
)

;; Student records
(define-map student-records
  { student: principal }
  {
    enrollments-total: uint,
    certifications-earned: uint,
    total-credentials: uint,
    enrolled-at: uint
  }
)

;; Performance metrics
(define-map performance-metrics
  { student: principal }
  {
    skill-score: uint,
    tier: uint,
    evaluated-at: uint
  }
)

;; Public functions

;; Launch a new certification program
(define-public (launch-certification 
  (course-title (string-ascii 100))
  (syllabus (string-ascii 500))
  (required-milestones uint)
  (credential-fee uint)
  (specialization (string-ascii 50)))
  (let
    (
      (certification-id (+ (var-get certification-counter) u1))
      (issuer tx-sender)
    )
    (asserts! (> required-milestones u0) ERR_INVALID_REQUIREMENTS)
    (asserts! (> credential-fee u0) ERR_INSUFFICIENT_STAKE)
    
    ;; Transfer credential fee to contract
    (try! (stx-transfer? credential-fee issuer (as-contract tx-sender)))
    
    ;; Launch certification
    (map-set certifications
      { certification-id: certification-id }
      {
        issuer: issuer,
        course-title: course-title,
        syllabus: syllabus,
        required-milestones: required-milestones,
        credential-fee: credential-fee,
        specialization: specialization,
        launched-at: stacks-block-height,
        is-open: true
      }
    )
    
    ;; Update certification counter
    (var-set certification-counter certification-id)
    
    ;; Update specialization index
    (index-specialization specialization)
    
    ;; Initialize issuer records if needed
    (initialize-student-records issuer)
    
    (ok certification-id)
  )
)

;; Enroll in a certification program
(define-public (enroll-certification (certification-id uint))
  (let
    (
      (certification (unwrap! (map-get? certifications { certification-id: certification-id }) ERR_CERTIFICATION_NOT_FOUND))
      (student tx-sender)
    )
    (asserts! (get is-open certification) ERR_CERTIFICATION_NOT_FOUND)
    
    ;; Check if student already enrolled
    (match (map-get? student-enrollments { student: student, certification-id: certification-id })
      existing-enrollment ERR_ALREADY_ENROLLED
      (begin
        ;; Create initial enrollment entry
        (map-set student-enrollments
          { student: student, certification-id: certification-id }
          {
            milestones-achieved: u0,
            certified: false,
            certified-at: none,
            credential-minted: false
          }
        )
        
        ;; Initialize student records if needed
        (initialize-student-records student)
        
        ;; Update student enrollment count
        (increment-enrollments student)
        
        (ok true)
      )
    )
  )
)

;; Complete a milestone
(define-public (complete-milestone (certification-id uint) (milestones-completed uint))
  (let
    (
      (certification (unwrap! (map-get? certifications { certification-id: certification-id }) ERR_CERTIFICATION_NOT_FOUND))
      (student tx-sender)
      (enrollment-data (unwrap! (map-get? student-enrollments { student: student, certification-id: certification-id }) ERR_CERTIFICATION_NOT_FOUND))
    )
    (asserts! (get is-open certification) ERR_CERTIFICATION_NOT_FOUND)
    (asserts! (not (get certified enrollment-data)) ERR_ALREADY_ENROLLED)
    (asserts! (> milestones-completed u0) ERR_INVALID_MILESTONE)
    
    (let
      (
        (updated-milestones (+ (get milestones-achieved enrollment-data) milestones-completed))
        (requirements (get required-milestones certification))
        (has-completed (>= updated-milestones requirements))
      )
      ;; Update milestone progress
      (map-set student-enrollments
        { student: student, certification-id: certification-id }
        {
          milestones-achieved: updated-milestones,
          certified: has-completed,
          certified-at: (if has-completed (some stacks-block-height) none),
          credential-minted: false
        }
      )
      
      ;; If certified, update student records
      (if has-completed
        (begin
          (increment-certifications student)
          (update-performance-metrics student)
        )
        true
      )
      
      (ok updated-milestones)
    )
  )
)

;; Mint credential for completed certification
(define-public (mint-credential (certification-id uint))
  (let
    (
      (certification (unwrap! (map-get? certifications { certification-id: certification-id }) ERR_CERTIFICATION_NOT_FOUND))
      (student tx-sender)
      (enrollment-data (unwrap! (map-get? student-enrollments { student: student, certification-id: certification-id }) ERR_CERTIFICATION_NOT_FOUND))
    )
    (asserts! (get certified enrollment-data) ERR_NOT_CERTIFIED)
    (asserts! (not (get credential-minted enrollment-data)) ERR_CREDENTIAL_ISSUED)
    
    (let
      (
        (credential-fee (get credential-fee certification))
      )
      ;; Transfer credential fee to student
      (try! (as-contract (stx-transfer? credential-fee tx-sender student)))
      
      ;; Mark credential as minted
      (map-set student-enrollments
        { student: student, certification-id: certification-id }
        (merge enrollment-data { credential-minted: true })
      )
      
      ;; Update student credentials count
      (add-credential student credential-fee)
      
      ;; Update total credentials issued
      (var-set total-credentials-issued (+ (var-get total-credentials-issued) credential-fee))
      
      (ok credential-fee)
    )
  )
)

;; Close certification program (only issuer can do this)
(define-public (close-certification (certification-id uint))
  (let
    (
      (certification (unwrap! (map-get? certifications { certification-id: certification-id }) ERR_CERTIFICATION_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get issuer certification)) ERR_ACCESS_DENIED)
    
    (map-set certifications
      { certification-id: certification-id }
      (merge certification { is-open: false })
    )
    
    (ok true)
  )
)

;; Private functions

;; Initialize student records
(define-private (initialize-student-records (student principal))
  (match (map-get? student-records { student: student })
    existing-records true
    (map-set student-records
      { student: student }
      {
        enrollments-total: u0,
        certifications-earned: u0,
        total-credentials: u0,
        enrolled-at: stacks-block-height
      }
    )
  )
)

;; Index specialization
(define-private (index-specialization (specialization (string-ascii 50)))
  (let
    (
      (current-count (default-to u0 (get certification-count (map-get? specialization-index { specialization: specialization }))))
    )
    (map-set specialization-index
      { specialization: specialization }
      { certification-count: (+ current-count u1) }
    )
  )
)

;; Increment enrollments
(define-private (increment-enrollments (student principal))
  (let
    (
      (records (unwrap-panic (map-get? student-records { student: student })))
    )
    (map-set student-records
      { student: student }
      (merge records { enrollments-total: (+ (get enrollments-total records) u1) })
    )
  )
)

;; Increment certifications
(define-private (increment-certifications (student principal))
  (let
    (
      (records (unwrap-panic (map-get? student-records { student: student })))
    )
    (map-set student-records
      { student: student }
      (merge records { certifications-earned: (+ (get certifications-earned records) u1) })
    )
  )
)

;; Add credential
(define-private (add-credential (student principal) (credential-fee uint))
  (let
    (
      (records (unwrap-panic (map-get? student-records { student: student })))
    )
    (map-set student-records
      { student: student }
      (merge records { total-credentials: (+ (get total-credentials records) credential-fee) })
    )
  )
)

;; Update performance metrics
(define-private (update-performance-metrics (student principal))
  (let
    (
      (records (unwrap-panic (map-get? student-records { student: student })))
      (skill-score (get certifications-earned records))
    )
    (map-set performance-metrics
      { student: student }
      {
        skill-score: skill-score,
        tier: u0,
        evaluated-at: stacks-block-height
      }
    )
  )
)

;; Read-only functions

;; Get certification details
(define-read-only (get-certification (certification-id uint))
  (map-get? certifications { certification-id: certification-id })
)

;; Get student enrollment
(define-read-only (get-student-enrollment (student principal) (certification-id uint))
  (map-get? student-enrollments { student: student, certification-id: certification-id })
)

;; Get student records
(define-read-only (get-student-records (student principal))
  (map-get? student-records { student: student })
)

;; Get performance metrics
(define-read-only (get-performance-metrics (student principal))
  (map-get? performance-metrics { student: student })
)

;; Get certification counter
(define-read-only (get-certification-counter)
  (var-get certification-counter)
)

;; Get total credentials issued
(define-read-only (get-total-credentials-issued)
  (var-get total-credentials-issued)
)

;; Get specialization info
(define-read-only (get-specialization-info (specialization (string-ascii 50)))
  (map-get? specialization-index { specialization: specialization })
)

;; Check if student is certified
(define-read-only (is-certified (student principal) (certification-id uint))
  (match (map-get? student-enrollments { student: student, certification-id: certification-id })
    enrollment-data (get certified enrollment-data)
    false
  )
)

;; Get completion rate
(define-read-only (get-completion-rate (student principal) (certification-id uint))
  (let
    (
      (certification (unwrap! (map-get? certifications { certification-id: certification-id }) (err u0)))
      (enrollment-data (unwrap! (map-get? student-enrollments { student: student, certification-id: certification-id }) (err u0)))
    )
    (ok (/ (* (get milestones-achieved enrollment-data) u100) (get required-milestones certification)))
  )
)