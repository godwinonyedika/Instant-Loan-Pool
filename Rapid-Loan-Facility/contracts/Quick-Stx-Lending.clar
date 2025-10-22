;; Decentralized Flash Loan Protocol Smart Contract
;; Provides instant, uncollateralized loans that must be repaid within the same transaction
;; Liquidity providers earn fees from flash loan operations with automated distribution

;; Error constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INSUFFICIENT-POOL-LIQUIDITY (err u101))
(define-constant ERR-LOAN-REPAYMENT-FAILED (err u102))
(define-constant ERR-INVALID-LOAN-AMOUNT (err u103))
(define-constant ERR-CALLBACK-EXECUTION-FAILED (err u104))
(define-constant ERR-REENTRANCY-GUARD-ACTIVE (err u105))
(define-constant ERR-INSUFFICIENT-SHARE-BALANCE (err u106))
(define-constant ERR-PROTOCOL-PAUSED (err u107))
(define-constant ERR-SHARE-MINT-CALCULATION-FAILED (err u108))
(define-constant ERR-INSUFFICIENT-FEE-BALANCE (err u109))
(define-constant ERR-TOKEN-TRANSFER-FAILED (err u110))
(define-constant ERR-NO-CLAIMABLE-REWARDS (err u111))
(define-constant ERR-INVALID-TIME-PERIOD (err u112))
(define-constant ERR-LOAN-LIMIT-EXCEEDED (err u113))

;; Protocol configuration constants
(define-constant contract-owner tx-sender)
(define-constant flash-loan-fee-basis-points u5)
(define-constant basis-points-denominator u10000)
(define-constant provider-fee-share-percentage u80)
(define-constant protocol-fee-share-percentage u20)
(define-constant max-loan-per-transaction-percentage u50)

;; State management variables
(define-data-var total-pool-liquidity uint u0)
(define-data-var accumulated-protocol-fees uint u0)
(define-data-var is-protocol-paused bool false)
(define-data-var is-flash-loan-active bool false)
(define-data-var protocol-event-counter uint u0)
(define-data-var total-fees-for-providers uint u0)
(define-data-var total-loans-executed uint u0)
(define-data-var total-volume-borrowed uint u0)
(define-data-var current-block-height uint u0)

;; Storage maps for liquidity provider data
(define-map liquidity-provider-deposits principal uint)
(define-map liquidity-provider-share-balances principal uint)
(define-map provider-unclaimed-rewards principal uint)
(define-map provider-total-rewards-earned principal uint)
(define-map provider-last-claim-block principal uint)

;; Storage maps for loan analytics and tracking
(define-map borrower-loan-count principal uint)
(define-map borrower-total-volume principal uint)
(define-map daily-loan-volume uint uint)
(define-map loan-execution-history uint {borrower: principal, amount: uint, fee: uint, block-height: uint})

;; Read-only function to get a provider's deposit amount
(define-read-only (get-provider-deposit-amount (provider-address principal))
  (default-to u0 (map-get? liquidity-provider-deposits provider-address))
)

;; Read-only function to get a provider's share balance
(define-read-only (get-provider-share-balance (provider-address principal))
  (default-to u0 (map-get? liquidity-provider-share-balances provider-address))
)

;; Read-only function to get total liquidity in the pool
(define-read-only (get-pool-total-liquidity)
  (var-get total-pool-liquidity)
)

;; Read-only function to get accumulated protocol fees
(define-read-only (get-accumulated-fees)
  (var-get accumulated-protocol-fees)
)

;; Read-only function to calculate the fee for a given loan amount
(define-read-only (calculate-loan-fee (loan-amount uint))
  (/ (* loan-amount flash-loan-fee-basis-points) basis-points-denominator)
)

;; Read-only function to get the contract's current STX balance
(define-read-only (get-contract-stx-balance)
  (stx-get-balance (as-contract tx-sender))
)

;; Read-only function to check if the protocol is paused
(define-read-only (is-paused)
  (var-get is-protocol-paused)
)

;; Read-only function to get unclaimed rewards for a provider
(define-read-only (get-unclaimed-rewards (provider-address principal))
  (default-to u0 (map-get? provider-unclaimed-rewards provider-address))
)

;; Read-only function to get total rewards earned by a provider
(define-read-only (get-total-rewards-earned (provider-address principal))
  (default-to u0 (map-get? provider-total-rewards-earned provider-address))
)

;; Read-only function to get borrower's loan count
(define-read-only (get-borrower-loan-count (borrower-address principal))
  (default-to u0 (map-get? borrower-loan-count borrower-address))
)

;; Read-only function to get borrower's total borrowed volume
(define-read-only (get-borrower-total-volume (borrower-address principal))
  (default-to u0 (map-get? borrower-total-volume borrower-address))
)

;; Read-only function to get daily loan volume for a specific day
(define-read-only (get-daily-volume (day-identifier uint))
  (default-to u0 (map-get? daily-loan-volume day-identifier))
)

;; Read-only function to get total loans executed
(define-read-only (get-total-loans-executed)
  (var-get total-loans-executed)
)

;; Read-only function to get total volume borrowed
(define-read-only (get-total-volume-borrowed)
  (var-get total-volume-borrowed)
)

;; Read-only function to calculate provider's share of rewards
(define-read-only (calculate-provider-reward-share (provider-address principal))
  (let (
    (provider-shares (get-provider-share-balance provider-address))
    (total-shares (var-get total-pool-liquidity))
    (available-provider-fees (var-get total-fees-for-providers))
  )
    (if (is-eq total-shares u0)
      u0
      (/ (* provider-shares available-provider-fees) total-shares)
    )
  )
)

;; Read-only function to get loan execution details by ID
(define-read-only (get-loan-details (loan-id uint))
  (map-get? loan-execution-history loan-id)
)

;; Read-only function to calculate maximum loan amount allowed
(define-read-only (get-max-loan-amount)
  (/ (* (get-contract-stx-balance) max-loan-per-transaction-percentage) u100)
)

;; Read-only function to get protocol statistics
(define-read-only (get-protocol-stats)
  {
    total-liquidity: (var-get total-pool-liquidity),
    total-loans: (var-get total-loans-executed),
    total-volume: (var-get total-volume-borrowed),
    protocol-fees: (var-get accumulated-protocol-fees),
    provider-fees: (var-get total-fees-for-providers),
    available-liquidity: (get-contract-stx-balance)
  }
)

;; Private function to mint shares for liquidity providers
(define-private (mint-provider-shares (provider-address principal) (deposit-amount uint))
  (let (
    (current-share-balance (get-provider-share-balance provider-address))
    (total-liquidity-supply (var-get total-pool-liquidity))
    (current-contract-balance (get-contract-stx-balance))
  )
    (if (is-eq current-contract-balance u0)
      ERR-INSUFFICIENT-POOL-LIQUIDITY
      (let (
        (shares-to-mint 
          (if (is-eq total-liquidity-supply u0)
            deposit-amount
            (/ (* deposit-amount total-liquidity-supply) current-contract-balance)
          )
        )
      )
        (map-set liquidity-provider-share-balances 
          provider-address 
          (+ current-share-balance shares-to-mint)
        )
        (ok shares-to-mint)
      )
    )
  )
)

;; Private function to burn shares when providers withdraw
(define-private (burn-provider-shares (provider-address principal) (shares-to-burn uint))
  (let (
    (current-share-balance (get-provider-share-balance provider-address))
  )
    (if (>= current-share-balance shares-to-burn)
      (begin
        (map-set liquidity-provider-share-balances 
          provider-address 
          (- current-share-balance shares-to-burn)
        )
        (ok true)
      )
      ERR-INSUFFICIENT-SHARE-BALANCE
    )
  )
)

;; Private function to distribute fees between protocol and providers
(define-private (distribute-loan-fees (total-fee uint))
  (let (
    (provider-portion (/ (* total-fee provider-fee-share-percentage) u100))
    (protocol-portion (/ (* total-fee protocol-fee-share-percentage) u100))
  )
    (begin
      (var-set total-fees-for-providers (+ (var-get total-fees-for-providers) provider-portion))
      (var-set accumulated-protocol-fees (+ (var-get accumulated-protocol-fees) protocol-portion))
      true
    )
  )
)

;; Private function to record loan execution in history
(define-private (record-loan-execution 
  (borrower-address principal) 
  (loan-amount uint) 
  (fee-amount uint)
)
  (let (
    (loan-id (var-get total-loans-executed))
    (current-height block-height)
    (day-id (/ current-height u144))
  )
    (begin
      (map-set loan-execution-history 
        loan-id 
        {
          borrower: borrower-address,
          amount: loan-amount,
          fee: fee-amount,
          block-height: current-height
        }
      )
      (map-set daily-loan-volume 
        day-id 
        (+ (get-daily-volume day-id) loan-amount)
      )
      true
    )
  )
)

;; Private function to update borrower statistics
(define-private (update-borrower-stats (borrower-address principal) (loan-amount uint))
  (let (
    (current-count (get-borrower-loan-count borrower-address))
    (current-volume (get-borrower-total-volume borrower-address))
  )
    (begin
      (map-set borrower-loan-count borrower-address (+ current-count u1))
      (map-set borrower-total-volume borrower-address (+ current-volume loan-amount))
      true
    )
  )
)

;; Public function for liquidity providers to deposit STX
(define-public (deposit-liquidity (deposit-amount uint))
  (let (
    (provider-current-deposits (get-provider-deposit-amount tx-sender))
    (current-total-liquidity (var-get total-pool-liquidity))
  )
    (asserts! (> deposit-amount u0) ERR-INVALID-LOAN-AMOUNT)
    (asserts! (not (var-get is-protocol-paused)) ERR-PROTOCOL-PAUSED)
    (asserts! (<= (+ provider-current-deposits deposit-amount) u340282366920938463463374607431768211455) ERR-INVALID-LOAN-AMOUNT)
    (asserts! (<= (+ current-total-liquidity deposit-amount) u340282366920938463463374607431768211455) ERR-INVALID-LOAN-AMOUNT)
    (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
    (map-set liquidity-provider-deposits 
      tx-sender 
      (+ provider-current-deposits deposit-amount)
    )
    (var-set total-pool-liquidity (+ current-total-liquidity deposit-amount))
    (try! (mint-provider-shares tx-sender deposit-amount))
    (ok true)
  )
)

;; Public function for liquidity providers to withdraw their liquidity
(define-public (withdraw-liquidity (shares-to-withdraw uint))
  (let (
    (provider-total-shares (get-provider-share-balance tx-sender))
    (pool-total-shares (var-get total-pool-liquidity))
    (amount-to-withdraw 
      (if (is-eq pool-total-shares u0)
        u0
        (/ (* shares-to-withdraw (get-contract-stx-balance)) pool-total-shares)
      )
    )
  )
    (if (> shares-to-withdraw provider-total-shares)
      ERR-INSUFFICIENT-SHARE-BALANCE
      (begin
        (try! (burn-provider-shares tx-sender shares-to-withdraw))
        (try! (as-contract (stx-transfer? amount-to-withdraw tx-sender tx-sender)))
        (let (
          (provider-current-deposits (get-provider-deposit-amount tx-sender))
        )
          (map-set liquidity-provider-deposits 
            tx-sender 
            (if (>= provider-current-deposits amount-to-withdraw)
              (- provider-current-deposits amount-to-withdraw)
              u0
            )
          )
        )
        (var-set total-pool-liquidity 
          (if (>= (var-get total-pool-liquidity) amount-to-withdraw)
            (- (var-get total-pool-liquidity) amount-to-withdraw)
            u0
          )
        )
        (ok amount-to-withdraw)
      )
    )
  )
)

;; Public function to execute a flash loan with enhanced tracking
(define-public (execute-flash-loan 
  (loan-amount uint) 
  (borrower-address principal) 
  (callback-contract-address principal)
)
  (let (
    (loan-fee (calculate-loan-fee loan-amount))
    (pool-available-liquidity (get-contract-stx-balance))
    (max-allowed-loan (get-max-loan-amount))
  )
    (asserts! (not (var-get is-protocol-paused)) ERR-PROTOCOL-PAUSED)
    (asserts! (not (var-get is-flash-loan-active)) ERR-REENTRANCY-GUARD-ACTIVE)
    (asserts! (> loan-amount u0) ERR-INVALID-LOAN-AMOUNT)
    (asserts! (<= loan-amount pool-available-liquidity) ERR-INSUFFICIENT-POOL-LIQUIDITY)
    (asserts! (<= loan-amount max-allowed-loan) ERR-LOAN-LIMIT-EXCEEDED)
    (asserts! (not (is-eq borrower-address tx-sender)) ERR-INVALID-LOAN-AMOUNT)
    (var-set is-flash-loan-active true)
    (try! (as-contract (stx-transfer? loan-amount tx-sender borrower-address)))
    (let (
      (balance-after-loan (get-contract-stx-balance))
      (required-balance (+ pool-available-liquidity loan-fee))
    )
      (if (< balance-after-loan required-balance)
        (begin
          (var-set is-flash-loan-active false)
          ERR-LOAN-REPAYMENT-FAILED
        )
        (begin
          (distribute-loan-fees loan-fee)
          (record-loan-execution tx-sender loan-amount loan-fee)
          (update-borrower-stats tx-sender loan-amount)
          (var-set total-loans-executed (+ (var-get total-loans-executed) u1))
          (var-set total-volume-borrowed (+ (var-get total-volume-borrowed) loan-amount))
          (var-set is-flash-loan-active false)
          (var-set protocol-event-counter (+ (var-get protocol-event-counter) u1))
          (ok true)
        )
      )
    )
  )
)

;; Public function for borrowers to repay flash loans
(define-public (repay-loan (original-loan-amount uint))
  (let (
    (loan-fee (calculate-loan-fee original-loan-amount))
    (total-repayment-amount (+ original-loan-amount loan-fee))
  )
    (stx-transfer? total-repayment-amount tx-sender (as-contract tx-sender))
  )
)

;; Public function for providers to claim their earned rewards
(define-public (claim-provider-rewards)
  (let (
    (provider-shares (get-provider-share-balance tx-sender))
    (total-shares (var-get total-pool-liquidity))
    (available-provider-fees (var-get total-fees-for-providers))
  )
    (if (is-eq total-shares u0)
      ERR-INSUFFICIENT-SHARE-BALANCE
      (let (
        (reward-amount (/ (* provider-shares available-provider-fees) total-shares))
        (current-unclaimed (get-unclaimed-rewards tx-sender))
        (total-earned (get-total-rewards-earned tx-sender))
      )
        (if (is-eq reward-amount u0)
          ERR-NO-CLAIMABLE-REWARDS
          (begin
            (try! (as-contract (stx-transfer? reward-amount tx-sender tx-sender)))
            (map-set provider-unclaimed-rewards tx-sender u0)
            (map-set provider-total-rewards-earned tx-sender (+ total-earned reward-amount))
            (map-set provider-last-claim-block tx-sender block-height)
            (var-set total-fees-for-providers (- available-provider-fees reward-amount))
            (ok reward-amount)
          )
        )
      )
    )
  )
)

;; Public function to get comprehensive borrower analytics
(define-public (get-borrower-analytics (borrower-address principal))
  (ok {
    loan-count: (get-borrower-loan-count borrower-address),
    total-volume: (get-borrower-total-volume borrower-address),
    average-loan-size: (if (is-eq (get-borrower-loan-count borrower-address) u0)
                         u0
                         (/ (get-borrower-total-volume borrower-address) 
                            (get-borrower-loan-count borrower-address)))
  })
)

;; Public function for owner to pause or unpause the protocol
(define-public (toggle-protocol-pause (should-pause bool))
  (if (is-eq tx-sender contract-owner)
    (begin
      (var-set is-protocol-paused should-pause)
      (ok true)
    )
    ERR-UNAUTHORIZED-ACCESS
  )
)

;; Public function for owner to withdraw accumulated protocol fees
(define-public (withdraw-protocol-fees (withdrawal-amount uint))
  (if (is-eq tx-sender contract-owner)
    (let (
      (available-fees (var-get accumulated-protocol-fees))
    )
      (if (> withdrawal-amount available-fees)
        ERR-INSUFFICIENT-FEE-BALANCE
        (begin
          (try! (as-contract (stx-transfer? withdrawal-amount tx-sender contract-owner)))
          (var-set accumulated-protocol-fees (- available-fees withdrawal-amount))
          (ok true)
        )
      )
    )
    ERR-UNAUTHORIZED-ACCESS
  )
)

;; Public function for owner to perform emergency withdrawal
(define-public (emergency-withdraw (withdrawal-amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> withdrawal-amount u0) ERR-INVALID-LOAN-AMOUNT)
    (asserts! (<= withdrawal-amount (get-contract-stx-balance)) ERR-INSUFFICIENT-POOL-LIQUIDITY)
    (as-contract (stx-transfer? withdrawal-amount tx-sender contract-owner))
  )
)