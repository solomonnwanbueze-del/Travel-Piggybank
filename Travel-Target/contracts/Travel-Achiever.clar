;; Travel Goals Savings Platform
;; A decentralized savings protocol for travel enthusiasts to set destination-based financial targets
;; Users create travel savings goals with milestone rewards, community support, and bonus incentives

(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-DEPOSIT-AMOUNT (err u101))
(define-constant ERR-GOAL-NOT-FOUND (err u102))
(define-constant ERR-DUPLICATE-GOAL (err u103))
(define-constant ERR-INSUFFICIENT-BALANCE (err u104))
(define-constant ERR-GOAL-NOT-ACTIVE (err u105))
(define-constant ERR-GOAL-ALREADY-COMPLETED (err u106))
(define-constant ERR-INVALID-DEADLINE (err u107))
(define-constant ERR-DEADLINE-PASSED (err u108))
(define-constant ERR-EARLY-WITHDRAWAL (err u109))
(define-constant ERR-MILESTONE-NOT-AVAILABLE (err u110))
(define-constant ERR-MILESTONE-NOT-REACHED (err u111))
(define-constant ERR-INVALID-INPUT (err u112))
(define-constant ERR-INVALID-GOAL-ID (err u113))
(define-constant ERR-STRING-VALIDATION-FAILED (err u114))

(define-constant contract-owner tx-sender)
(define-constant min-deposit-amount u1000000)
(define-constant max-goals-per-user u10)
(define-constant goal-completion-bonus-percent u5)
(define-constant early-withdrawal-penalty-percent u10)
(define-constant max-goal-id u1000000)
(define-constant max-reward-amount u1000000000)

(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-COMPLETED u2)
(define-constant STATUS-CANCELLED u3)

(define-data-var next-goal-id uint u1)
(define-data-var total-platform-deposits uint u0)
(define-data-var contract-balance uint u0)
(define-data-var rewards-pool-balance uint u0)

(define-map travel-goals
  { goal-id: uint }
  {
    owner: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    target-amount: uint,
    current-amount: uint,
    deadline-block: uint,
    status: uint,
    created-at: uint,
    completed-at: (optional uint),
    destination: (string-ascii 50),
    bonus-claimed: bool
  }
)

(define-map user-goals-index
  { user: principal }
  { goal-count: uint, active-goals: (list 10 uint) }
)

(define-map user-stats
  { user: principal }
  { total-deposits: uint, completed-goals: uint, total-rewards: uint }
)

(define-map goal-contributions
  { goal-id: uint, contributor: principal }
  { total-contributed: uint, deposit-count: uint, last-deposit-at: uint }
)

(define-map goal-milestones
  { goal-id: uint }
  {
    reached-25-percent: bool,
    reached-50-percent: bool,
    reached-75-percent: bool,
    reached-100-percent: bool
  }
)

(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-goal-owner (goal-id uint))
  (match (map-get? travel-goals { goal-id: goal-id })
    goal-data (is-eq tx-sender (get owner goal-data))
    false
  )
)

(define-private (meets-minimum-deposit (amount uint))
  (>= amount min-deposit-amount)
)

(define-private (is-valid-future-block (deadline-height uint))
  (> deadline-height u0)
)

(define-private (calculate-completion-bonus (principal-amount uint))
  (/ (* principal-amount goal-completion-bonus-percent) u100)
)

(define-private (calculate-withdrawal-penalty (amount uint))
  (/ (* amount early-withdrawal-penalty-percent) u100)
)

(define-private (get-current-block-height)
  u1
)

(define-private (is-valid-goal-id (goal-id uint))
  (and (> goal-id u0) (< goal-id max-goal-id))
)

(define-private (is-non-empty-string (text (string-ascii 500)))
  (> (len text) u0)
)

(define-private (is-valid-title (title (string-ascii 100)))
  (and (> (len title) u0) (<= (len title) u100))
)

(define-private (is-valid-description (desc (string-ascii 500)))
  (and (> (len desc) u0) (<= (len desc) u500))
)

(define-private (is-valid-destination (dest (string-ascii 50)))
  (and (> (len dest) u0) (<= (len dest) u50))
)

(define-private (is-safe-amount (amount uint))
  (and (> amount u0) (<= amount max-reward-amount))
)

(define-private (is-valid-principal (address principal))
  (not (is-eq address (as-contract tx-sender)))
)

(define-private (update-milestone-progress (goal-id uint) (current-balance uint) (target-balance uint))
  (if (and (is-valid-goal-id goal-id) (> target-balance u0))
    (let (
      (progress-percent (/ (* current-balance u100) target-balance))
      (current-milestones (default-to 
        { reached-25-percent: false, reached-50-percent: false, reached-75-percent: false, reached-100-percent: false }
        (map-get? goal-milestones { goal-id: goal-id })
      ))
    )
      (map-set goal-milestones { goal-id: goal-id }
        (merge current-milestones {
          reached-25-percent: (or (get reached-25-percent current-milestones) (>= progress-percent u25)),
          reached-50-percent: (or (get reached-50-percent current-milestones) (>= progress-percent u50)),
          reached-75-percent: (or (get reached-75-percent current-milestones) (>= progress-percent u75)),
          reached-100-percent: (or (get reached-100-percent current-milestones) (>= progress-percent u100))
        })
      )
    )
    false
  )
)

(define-private (add-goal-to-user-index (user-address principal) (goal-id uint))
  (if (is-valid-goal-id goal-id)
    (let (
      (user-data (default-to { goal-count: u0, active-goals: (list) } 
                            (map-get? user-goals-index { user: user-address })))
      (current-goals (get active-goals user-data))
    )
      (match (as-max-len? (append current-goals goal-id) u10)
        updated-list (begin
          (map-set user-goals-index { user: user-address }
            {
              goal-count: (+ (get goal-count user-data) u1),
              active-goals: updated-list
            }
          )
          true
        )
        false
      )
    )
    false
  )
)

(define-private (remove-goal-from-list (goal-list (list 10 uint)) (goal-to-remove uint))
  (fold filter-goal-from-list goal-list { target-id: goal-to-remove, result-list: (list) })
)

(define-private (filter-goal-from-list (current-goal uint) (accumulator { target-id: uint, result-list: (list 10 uint) }))
  (if (is-eq current-goal (get target-id accumulator))
    accumulator
    (let (
      (existing-list (get result-list accumulator))
      (appended-list (append existing-list current-goal))
    )
      (match (as-max-len? appended-list u10)
        valid-list {
          target-id: (get target-id accumulator),
          result-list: valid-list
        }
        accumulator
      )
    )
  )
)

(define-private (remove-goal-from-user-index (user-address principal) (goal-to-remove uint))
  (if (is-valid-goal-id goal-to-remove)
    (match (map-get? user-goals-index { user: user-address })
      user-data (let (
        (current-goals (get active-goals user-data))
        (filtered-result (remove-goal-from-list current-goals goal-to-remove))
      )
        (map-set user-goals-index { user: user-address }
          {
            goal-count: (get goal-count user-data),
            active-goals: (get result-list filtered-result)
          }
        )
      )
      false
    )
    false
  )
)

(define-public (create-travel-goal 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (target-amount uint)
  (deadline-block uint)
  (destination (string-ascii 50))
)
  (let (
    (goal-id (var-get next-goal-id))
    (user-data (default-to { goal-count: u0, active-goals: (list) } 
                          (map-get? user-goals-index { user: tx-sender })))
  )
    (asserts! (is-valid-title title) ERR-STRING-VALIDATION-FAILED)
    (asserts! (is-valid-description description) ERR-STRING-VALIDATION-FAILED)
    (asserts! (is-valid-destination destination) ERR-STRING-VALIDATION-FAILED)
    (asserts! (meets-minimum-deposit target-amount) ERR-INVALID-DEPOSIT-AMOUNT)
    (asserts! (is-valid-future-block deadline-block) ERR-INVALID-DEADLINE)
    (asserts! (< (get goal-count user-data) max-goals-per-user) ERR-INVALID-DEPOSIT-AMOUNT)
    
    (map-set travel-goals { goal-id: goal-id }
      {
        owner: tx-sender,
        title: title,
        description: description,
        target-amount: target-amount,
        current-amount: u0,
        deadline-block: deadline-block,
        status: STATUS-ACTIVE,
        created-at: (get-current-block-height),
        completed-at: none,
        destination: destination,
        bonus-claimed: false
      }
    )
    
    (map-set goal-milestones { goal-id: goal-id }
      { reached-25-percent: false, reached-50-percent: false, reached-75-percent: false, reached-100-percent: false }
    )
    
    (add-goal-to-user-index tx-sender goal-id)
    
    (var-set next-goal-id (+ goal-id u1))
    
    (print {
      event: "goal-created",
      goal-id: goal-id,
      owner: tx-sender,
      title: title,
      target-amount: target-amount,
      deadline: deadline-block
    })
    
    (ok goal-id)
  )
)

(define-public (contribute-to-goal (goal-id uint) (deposit-amount uint))
  (let (
    (goal-data (unwrap! (map-get? travel-goals { goal-id: goal-id }) ERR-GOAL-NOT-FOUND))
    (contributor-record (default-to 
      { total-contributed: u0, deposit-count: u0, last-deposit-at: u0 }
      (map-get? goal-contributions { goal-id: goal-id, contributor: tx-sender })))
  )
    (asserts! (is-valid-goal-id goal-id) ERR-INVALID-GOAL-ID)
    (asserts! (meets-minimum-deposit deposit-amount) ERR-INVALID-DEPOSIT-AMOUNT)
    (asserts! (is-eq (get status goal-data) STATUS-ACTIVE) ERR-GOAL-NOT-ACTIVE)
    
    (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
    
    (let (
      (new-balance (+ (get current-amount goal-data) deposit-amount))
      (goal-reached (>= new-balance (get target-amount goal-data)))
      (validated-goal-id goal-id)
    )
      (map-set travel-goals { goal-id: validated-goal-id }
        (merge goal-data {
          current-amount: new-balance,
          status: (if goal-reached STATUS-COMPLETED STATUS-ACTIVE),
          completed-at: (if goal-reached (some (get-current-block-height)) none)
        })
      )
      
      (update-milestone-progress validated-goal-id new-balance (get target-amount goal-data))
      
      (map-set goal-contributions { goal-id: validated-goal-id, contributor: tx-sender }
        {
          total-contributed: (+ (get total-contributed contributor-record) deposit-amount),
          deposit-count: (+ (get deposit-count contributor-record) u1),
          last-deposit-at: (get-current-block-height)
        }
      )
      
      (let (
        (stats (default-to 
          { total-deposits: u0, completed-goals: u0, total-rewards: u0 }
          (map-get? user-stats { user: tx-sender })))
      )
        (map-set user-stats { user: tx-sender }
          (merge stats {
            total-deposits: (+ (get total-deposits stats) deposit-amount),
            completed-goals: (if (and goal-reached (is-eq tx-sender (get owner goal-data))) 
                               (+ (get completed-goals stats) u1)
                               (get completed-goals stats))
          })
        )
      )
      
      (var-set total-platform-deposits (+ (var-get total-platform-deposits) deposit-amount))
      (var-set contract-balance (+ (var-get contract-balance) deposit-amount))
      
      (print {
        event: "contribution-made",
        goal-id: validated-goal-id,
        contributor: tx-sender,
        amount: deposit-amount,
        new-total: new-balance,
        goal-reached: goal-reached
      })
      
      (ok new-balance)
    )
  )
)

(define-public (withdraw-contribution (goal-id uint))
  (let (
    (goal-data (unwrap! (map-get? travel-goals { goal-id: goal-id }) ERR-GOAL-NOT-FOUND))
    (contribution-data (unwrap! (map-get? goal-contributions { goal-id: goal-id, contributor: tx-sender }) ERR-UNAUTHORIZED-ACCESS))
    (contributed-amount (get total-contributed contribution-data))
  )
    (asserts! (is-valid-goal-id goal-id) ERR-INVALID-GOAL-ID)
    (asserts! (> contributed-amount u0) ERR-INSUFFICIENT-BALANCE)
    
    (let (
      (is-completed (is-eq (get status goal-data) STATUS-COMPLETED))
      (deadline-reached true)
      (is-owner (is-eq tx-sender (get owner goal-data)))
      (withdrawal-amount 
        (if (and is-completed is-owner)
          (+ contributed-amount (calculate-completion-bonus contributed-amount))
          contributed-amount
        )
      )
      (validated-goal-id goal-id)
    )
      (try! (as-contract (stx-transfer? withdrawal-amount tx-sender tx-sender)))
      
      (map-delete goal-contributions { goal-id: validated-goal-id, contributor: tx-sender })
      
      (var-set contract-balance (- (var-get contract-balance) withdrawal-amount))
      
      (map-set travel-goals { goal-id: validated-goal-id }
        (merge goal-data {
          current-amount: (- (get current-amount goal-data) contributed-amount)
        })
      )
      
      (print {
        event: "withdrawal-processed",
        goal-id: validated-goal-id,
        user: tx-sender,
        amount: withdrawal-amount
      })
      
      (ok withdrawal-amount)
    )
  )
)

(define-public (claim-milestone-reward (goal-id uint) (milestone-percent uint))
  (let (
    (goal-data (unwrap! (map-get? travel-goals { goal-id: goal-id }) ERR-GOAL-NOT-FOUND))
    (milestones (unwrap! (map-get? goal-milestones { goal-id: goal-id }) ERR-GOAL-NOT-FOUND))
    (contribution-data (unwrap! (map-get? goal-contributions { goal-id: goal-id, contributor: tx-sender }) ERR-UNAUTHORIZED-ACCESS))
  )
    (asserts! (is-valid-goal-id goal-id) ERR-INVALID-GOAL-ID)
    (asserts! (or (is-eq milestone-percent u25) (is-eq milestone-percent u50) (is-eq milestone-percent u75) (is-eq milestone-percent u100)) ERR-MILESTONE-NOT-AVAILABLE)
    
    (let (
      (milestone-reached 
        (if (is-eq milestone-percent u25) (get reached-25-percent milestones)
          (if (is-eq milestone-percent u50) (get reached-50-percent milestones)
            (if (is-eq milestone-percent u75) (get reached-75-percent milestones)
              (get reached-100-percent milestones)))))
      (reward-amount (/ (* (get total-contributed contribution-data) milestone-percent) u1000))
    )
      (asserts! milestone-reached ERR-MILESTONE-NOT-REACHED)
      (asserts! (is-safe-amount reward-amount) ERR-INVALID-DEPOSIT-AMOUNT)
      
      (try! (as-contract (stx-transfer? reward-amount tx-sender tx-sender)))
      
      (let (
        (current-pool (var-get rewards-pool-balance))
        (new-pool (+ current-pool reward-amount))
      )
        (asserts! (>= new-pool current-pool) ERR-INVALID-DEPOSIT-AMOUNT)
        (var-set rewards-pool-balance new-pool)
      )
      
      (print {
        event: "milestone-reward-claimed",
        goal-id: goal-id,
        user: tx-sender,
        milestone: milestone-percent,
        reward: reward-amount
      })
      
      (ok reward-amount)
    )
  )
)

(define-public (cancel-goal (goal-id uint))
  (let (
    (goal-data (unwrap! (map-get? travel-goals { goal-id: goal-id }) ERR-GOAL-NOT-FOUND))
  )
    (asserts! (is-valid-goal-id goal-id) ERR-INVALID-GOAL-ID)
    (asserts! (is-goal-owner goal-id) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get status goal-data) STATUS-ACTIVE) ERR-GOAL-NOT-ACTIVE)
    
    (map-set travel-goals { goal-id: goal-id }
      (merge goal-data { status: STATUS-CANCELLED })
    )
    
    (remove-goal-from-user-index tx-sender goal-id)
    
    (print {
      event: "goal-cancelled",
      goal-id: goal-id,
      owner: tx-sender
    })
    
    (ok true)
  )
)

(define-read-only (get-goal-details (goal-id uint))
  (map-get? travel-goals { goal-id: goal-id })
)

(define-read-only (get-user-goals (user-address principal))
  (map-get? user-goals-index { user: user-address })
)

(define-read-only (get-user-statistics (user-address principal))
  (map-get? user-stats { user: user-address })
)

(define-read-only (get-contribution-details (goal-id uint) (contributor-address principal))
  (map-get? goal-contributions { goal-id: goal-id, contributor: contributor-address })
)

(define-read-only (get-goal-milestones (goal-id uint))
  (map-get? goal-milestones { goal-id: goal-id })
)

(define-read-only (get-platform-statistics)
  {
    total-goals: (- (var-get next-goal-id) u1),
    total-deposits: (var-get total-platform-deposits),
    contract-balance: (var-get contract-balance),
    rewards-pool: (var-get rewards-pool-balance)
  }
)

(define-read-only (get-goal-progress (goal-id uint))
  (match (map-get? travel-goals { goal-id: goal-id })
    goal-data 
      (let (
        (current-funds (get current-amount goal-data))
        (target-funds (get target-amount goal-data))
      )
        (some {
          progress-percent: (if (> target-funds u0) (/ (* current-funds u100) target-funds) u0),
          amount-remaining: (if (> target-funds current-funds) (- target-funds current-funds) u0),
          is-completed: (>= current-funds target-funds)
        })
      )
    none
  )
)

(define-public (fund-rewards-pool (amount uint))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-safe-amount amount) ERR-INVALID-DEPOSIT-AMOUNT)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (let (
      (current-pool (var-get rewards-pool-balance))
      (new-pool (+ current-pool amount))
    )
      (asserts! (>= new-pool current-pool) ERR-INVALID-DEPOSIT-AMOUNT)
      (var-set rewards-pool-balance new-pool)
    )
    (ok true)
  )
)

(define-public (emergency-withdraw (recipient-address principal) (amount uint))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-safe-amount amount) ERR-INVALID-DEPOSIT-AMOUNT)
    (asserts! (is-valid-principal recipient-address) ERR-INVALID-INPUT)
    
    (try! (as-contract (stx-transfer? amount tx-sender recipient-address)))
    (ok true)
  )
)