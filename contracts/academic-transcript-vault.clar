;; Academic Transcript Vault Smart Contract
;; A decentralized system for universities to issue tamper-proof academic records

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-university-not-found (err u102))
(define-constant err-university-already-exists (err u103))
(define-constant err-transcript-not-found (err u104))
(define-constant err-invalid-data (err u105))
(define-constant err-access-denied (err u106))
(define-constant err-university-suspended (err u107))
(define-constant err-course-not-found (err u108))
(define-constant err-invalid-grade (err u109))
(define-constant err-already-has-access (err u110))
(define-constant err-no-access (err u111))

;; Data Variables
(define-data-var university-nonce uint u0)
(define-data-var transcript-nonce uint u0)
(define-data-var course-nonce uint u0)

;; Data Maps

;; University registry with verification status
(define-map universities
  principal
  {
    name: (string-ascii 100),
    domain: (string-ascii 50),
    active: bool,
    registration-block: uint,
    total-transcripts-issued: uint
  }
)

;; Transcript records storage
(define-map transcripts
  uint
  {
    student: principal,
    university: principal,
    degree-type: (string-ascii 50),
    major: (string-ascii 50),
    graduation-year: uint,
    gpa: uint,
    total-credits: uint,
    issue-date: uint,
    is-verified: bool,
    revoked: bool
  }
)

;; Course records within transcripts
(define-map course-records
  uint
  {
    transcript-id: uint,
    course-code: (string-ascii 20),
    course-name: (string-ascii 100),
    credits: uint,
    grade: (string-ascii 5),
    semester: (string-ascii 20),
    year: uint
  }
)

;; Student transcript ownership mapping
(define-map student-transcripts
  { student: principal, index: uint }
  uint
)

;; Track number of transcripts per student
(define-map student-transcript-count
  principal
  uint
)

;; Access control - who can view detailed transcript data
(define-map transcript-access
  { transcript-id: uint, viewer: principal }
  {
    granted-by: principal,
    grant-date: uint,
    expiry-block: (optional uint),
    access-type: (string-ascii 20)
  }
)

;; University administrators
(define-map university-admins
  { university: principal, admin: principal }
  {
    added-date: uint,
    active: bool
  }
)

;; Transcript course count
(define-map transcript-course-count
  uint
  uint
)

;; Read-only functions

;; Get university details
(define-read-only (get-university (university principal))
  (map-get? universities university)
)

;; Get transcript details
(define-read-only (get-transcript (transcript-id uint))
  (map-get? transcripts transcript-id)
)

;; Get course record
(define-read-only (get-course-record (course-id uint))
  (map-get? course-records course-id)
)

;; Check if university is registered and active
(define-read-only (is-university-active (university principal))
  (match (map-get? universities university)
    uni-data (get active uni-data)
    false
  )
)

;; Check if caller has access to view transcript
(define-read-only (has-transcript-access (transcript-id uint) (viewer principal))
  (let
    (
      (transcript (unwrap! (map-get? transcripts transcript-id) false))
      (student (get student transcript))
      (university (get university transcript))
    )
    (or
      (is-eq viewer student)
      (is-eq viewer university)
      (is-some (map-get? transcript-access { transcript-id: transcript-id, viewer: viewer }))
    )
  )
)

;; Get student transcript count
(define-read-only (get-student-transcript-count (student principal))
  (default-to u0 (map-get? student-transcript-count student))
)

;; Get student transcript by index
(define-read-only (get-student-transcript-id (student principal) (index uint))
  (map-get? student-transcripts { student: student, index: index })
)

;; Verify if transcript is authentic and not revoked
(define-read-only (verify-transcript (transcript-id uint))
  (match (map-get? transcripts transcript-id)
    transcript
      (ok {
        exists: true,
        verified: (get is-verified transcript),
        revoked: (get revoked transcript),
        university: (get university transcript),
        issue-date: (get issue-date transcript)
      })
    (ok { exists: false, verified: false, revoked: false, university: contract-owner, issue-date: u0 })
  )
)

;; Get transcript summary (public info only)
(define-read-only (get-transcript-summary (transcript-id uint))
  (match (map-get? transcripts transcript-id)
    transcript
      (ok {
        university: (get university transcript),
        degree-type: (get degree-type transcript),
        graduation-year: (get graduation-year transcript),
        is-verified: (get is-verified transcript),
        revoked: (get revoked transcript)
      })
    err-transcript-not-found
  )
)

;; Get number of courses in transcript
(define-read-only (get-transcript-course-count (transcript-id uint))
  (default-to u0 (map-get? transcript-course-count transcript-id))
)

;; Check if principal is university admin
(define-read-only (is-university-admin (university principal) (admin principal))
  (match (map-get? university-admins { university: university, admin: admin })
    admin-data (get active admin-data)
    false
  )
)

;; Public functions

;; Register a new university (only contract owner)
(define-public (register-university (name (string-ascii 100)) (domain (string-ascii 50)))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-eq caller contract-owner) err-owner-only)
    (asserts! (is-none (map-get? universities caller)) err-university-already-exists)
    (asserts! (> (len name) u0) err-invalid-data)
    (asserts! (> (len domain) u0) err-invalid-data)
    
    (map-set universities caller
      {
        name: name,
        domain: domain,
        active: true,
        registration-block: stacks-block-height,
        total-transcripts-issued: u0
      }
    )
    (ok true)
  )
)

;; Register university by principal (owner registers on behalf)
(define-public (register-university-by-principal 
    (university principal) 
    (name (string-ascii 100)) 
    (domain (string-ascii 50)))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-eq caller contract-owner) err-owner-only)
    (asserts! (is-none (map-get? universities university)) err-university-already-exists)
    (asserts! (> (len name) u0) err-invalid-data)
    (asserts! (> (len domain) u0) err-invalid-data)
    
    (map-set universities university
      {
        name: name,
        domain: domain,
        active: true,
        registration-block: stacks-block-height,
        total-transcripts-issued: u0
      }
    )
    (ok true)
  )
)

;; Suspend or activate a university (only owner)
(define-public (set-university-status (university principal) (active bool))
  (let
    (
      (caller tx-sender)
      (uni-data (unwrap! (map-get? universities university) err-university-not-found))
    )
    (asserts! (is-eq caller contract-owner) err-owner-only)
    
    (map-set universities university
      (merge uni-data { active: active })
    )
    (ok true)
  )
)

;; Add university administrator
(define-public (add-university-admin (admin principal))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-university-active caller) err-university-not-found)
    
    (map-set university-admins 
      { university: caller, admin: admin }
      {
        added-date: stacks-block-height,
        active: true
      }
    )
    (ok true)
  )
)

;; Remove university administrator
(define-public (remove-university-admin (admin principal))
  (let
    (
      (caller tx-sender)
      (admin-data (unwrap! (map-get? university-admins { university: caller, admin: admin }) err-not-authorized))
    )
    (asserts! (is-university-active caller) err-university-not-found)
    
    (map-set university-admins
      { university: caller, admin: admin }
      (merge admin-data { active: false })
    )
    (ok true)
  )
)

;; Issue a new transcript
(define-public (issue-transcript
    (student principal)
    (degree-type (string-ascii 50))
    (major (string-ascii 50))
    (graduation-year uint)
    (gpa uint))
  (let
    (
      (caller tx-sender)
      (transcript-id (+ (var-get transcript-nonce) u1))
      (uni-data (unwrap! (map-get? universities caller) err-university-not-found))
      (student-count (get-student-transcript-count student))
    )
    (asserts! (get active uni-data) err-university-suspended)
    (asserts! (> (len degree-type) u0) err-invalid-data)
    (asserts! (> (len major) u0) err-invalid-data)
    (asserts! (> graduation-year u1900) err-invalid-data)
    (asserts! (<= gpa u4000) err-invalid-data)
    
    (map-set transcripts transcript-id
      {
        student: student,
        university: caller,
        degree-type: degree-type,
        major: major,
        graduation-year: graduation-year,
        gpa: gpa,
        total-credits: u0,
        issue-date: stacks-block-height,
        is-verified: true,
        revoked: false
      }
    )
    
    (map-set student-transcripts
      { student: student, index: student-count }
      transcript-id
    )
    
    (map-set student-transcript-count student (+ student-count u1))
    (map-set transcript-course-count transcript-id u0)
    
    (map-set universities caller
      (merge uni-data { total-transcripts-issued: (+ (get total-transcripts-issued uni-data) u1) })
    )
    
    (var-set transcript-nonce transcript-id)
    (ok transcript-id)
  )
)

;; Add course record to transcript
(define-public (add-course-record
    (transcript-id uint)
    (course-code (string-ascii 20))
    (course-name (string-ascii 100))
    (credits uint)
    (grade (string-ascii 5))
    (semester (string-ascii 20))
    (year uint))
  (let
    (
      (caller tx-sender)
      (transcript (unwrap! (map-get? transcripts transcript-id) err-transcript-not-found))
      (course-id (+ (var-get course-nonce) u1))
      (course-count (get-transcript-course-count transcript-id))
    )
    (asserts! (is-eq caller (get university transcript)) err-not-authorized)
    (asserts! (not (get revoked transcript)) err-invalid-data)
    (asserts! (> (len course-code) u0) err-invalid-data)
    (asserts! (> (len course-name) u0) err-invalid-data)
    (asserts! (> credits u0) err-invalid-data)
    (asserts! (> (len grade) u0) err-invalid-grade)
    
    (map-set course-records course-id
      {
        transcript-id: transcript-id,
        course-code: course-code,
        course-name: course-name,
        credits: credits,
        grade: grade,
        semester: semester,
        year: year
      }
    )
    
    (map-set transcript-course-count transcript-id (+ course-count u1))
    
    (map-set transcripts transcript-id
      (merge transcript { total-credits: (+ (get total-credits transcript) credits) })
    )
    
    (var-set course-nonce course-id)
    (ok course-id)
  )
)

;; Grant access to view transcript
(define-public (grant-transcript-access
    (transcript-id uint)
    (viewer principal)
    (access-type (string-ascii 20))
    (expiry-block (optional uint)))
  (let
    (
      (caller tx-sender)
      (transcript (unwrap! (map-get? transcripts transcript-id) err-transcript-not-found))
    )
    (asserts! (is-eq caller (get student transcript)) err-not-authorized)
    (asserts! (is-none (map-get? transcript-access { transcript-id: transcript-id, viewer: viewer })) 
              err-already-has-access)
    
    (map-set transcript-access
      { transcript-id: transcript-id, viewer: viewer }
      {
        granted-by: caller,
        grant-date: stacks-block-height,
        expiry-block: expiry-block,
        access-type: access-type
      }
    )
    (ok true)
  )
)

;; Revoke access to view transcript
(define-public (revoke-transcript-access (transcript-id uint) (viewer principal))
  (let
    (
      (caller tx-sender)
      (transcript (unwrap! (map-get? transcripts transcript-id) err-transcript-not-found))
    )
    (asserts! (is-eq caller (get student transcript)) err-not-authorized)
    (asserts! (is-some (map-get? transcript-access { transcript-id: transcript-id, viewer: viewer })) 
              err-no-access)
    
    (map-delete transcript-access { transcript-id: transcript-id, viewer: viewer })
    (ok true)
  )
)

;; Revoke a transcript (university only)
(define-public (revoke-transcript (transcript-id uint) (reason (string-ascii 200)))
  (let
    (
      (caller tx-sender)
      (transcript (unwrap! (map-get? transcripts transcript-id) err-transcript-not-found))
    )
    (asserts! (or 
                (is-eq caller (get university transcript))
                (is-university-admin (get university transcript) caller))
              err-not-authorized)
    (asserts! (> (len reason) u0) err-invalid-data)
    
    (map-set transcripts transcript-id
      (merge transcript { revoked: true })
    )
    (ok true)
  )
)

;; Update GPA on transcript
(define-public (update-transcript-gpa (transcript-id uint) (new-gpa uint))
  (let
    (
      (caller tx-sender)
      (transcript (unwrap! (map-get? transcripts transcript-id) err-transcript-not-found))
    )
    (asserts! (is-eq caller (get university transcript)) err-not-authorized)
    (asserts! (not (get revoked transcript)) err-invalid-data)
    (asserts! (<= new-gpa u4000) err-invalid-data)
    
    (map-set transcripts transcript-id
      (merge transcript { gpa: new-gpa })
    )
    (ok true)
  )
)

;; Get detailed transcript (requires access)
(define-public (get-detailed-transcript (transcript-id uint))
  (let
    (
      (caller tx-sender)
      (transcript (unwrap! (map-get? transcripts transcript-id) err-transcript-not-found))
    )
    (asserts! (has-transcript-access transcript-id caller) err-access-denied)
    (ok transcript)
  )
)

;; Batch issue transcripts for efficiency
(define-public (batch-issue-transcripts
    (student1 principal) (degree1 (string-ascii 50)) (major1 (string-ascii 50)) (year1 uint) (gpa1 uint)
    (student2 principal) (degree2 (string-ascii 50)) (major2 (string-ascii 50)) (year2 uint) (gpa2 uint))
  (let
    (
      (id1 (unwrap! (issue-transcript student1 degree1 major1 year1 gpa1) err-invalid-data))
      (id2 (unwrap! (issue-transcript student2 degree2 major2 year2 gpa2) err-invalid-data))
    )
    (ok { transcript-id-1: id1, transcript-id-2: id2 })
  )
)

;; title: academic-transcript-vault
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

