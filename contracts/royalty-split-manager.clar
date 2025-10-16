
;; royalty-split-manager
;; Manages royalty distribution agreements and handles payment splitting

(define-data-var contract-owner principal tx-sender)

;; Data structures
(define-map royalty-splits
    {song-id: uint}
    {
        owner: principal,
        collaborators: (list 10 {collaborator: principal, share: uint}),
        total-shares: uint,
        total-earnings: uint
    }
)

(define-map pending-payments
    {collaborator: principal}
    {amount: uint}
)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-SHARES (err u101))
(define-constant ERR-SONG-EXISTS (err u102))
(define-constant ERR-SONG-NOT-FOUND (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-INVALID-COLLABORATOR (err u105))

;; Public functions

;; Create a new royalty split agreement
(define-public (create-split 
    (song-id uint)
    (collaborators (list 10 {collaborator: principal, share: uint})))
    (let
        ((total (fold + (map get-share collaborators) u0)))
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq total u100) ERR-INVALID-SHARES)
        (asserts! (is-none (map-get? royalty-splits {song-id: song-id})) ERR-SONG-EXISTS)
        
        (ok (map-set royalty-splits
            {song-id: song-id}
            {
                owner: tx-sender,
                collaborators: collaborators,
                total-shares: u100,
                total-earnings: u0
            }
        ))
    )
)

;; Update existing royalty split
(define-public (update-split
    (song-id uint)
    (collaborators (list 10 {collaborator: principal, share: uint})))
    (let 
        ((split (unwrap! (map-get? royalty-splits {song-id: song-id}) ERR-SONG-NOT-FOUND))
         (total (fold + (map get-share collaborators) u0)))
        
        (asserts! (is-eq tx-sender (get owner split)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq total u100) ERR-INVALID-SHARES)
        
        (ok (map-set royalty-splits
            {song-id: song-id}
            {
                owner: (get owner split),
                collaborators: collaborators,
                total-shares: u100,
                total-earnings: (get total-earnings split)
            }
        ))
    )
)

;; Process royalty payment for a song
(define-public (process-payment
    (song-id uint)
    (payment-amount uint))
    (let
        ((split (unwrap! (map-get? royalty-splits {song-id: song-id}) ERR-SONG-NOT-FOUND)))
        
        ;; Update total earnings
        (map-set royalty-splits
            {song-id: song-id}
            (merge split {total-earnings: (+ (get total-earnings split) payment-amount)}))
        
        ;; Distribute payments to collaborators
        (map distribute-payment-wrapper (get collaborators split))
        (ok true)
    )
)

(define-private (distribute-payment-wrapper (entry {collaborator: principal, share: uint}))
    (distribute-payment entry (get share entry))
)

;; Withdraw accumulated royalties
(define-public (withdraw-royalties)
    (let ((payment (unwrap! (map-get? pending-payments {collaborator: tx-sender}) ERR-INSUFFICIENT-FUNDS)))
        (map-delete pending-payments {collaborator: tx-sender})
        (ok payment)
    )
)

;; Read-only functions

;; Get royalty split details for a song
(define-read-only (get-split-details (song-id uint))
    (ok (unwrap! (map-get? royalty-splits {song-id: song-id}) ERR-SONG-NOT-FOUND))
)

;; Get pending payment amount for a collaborator
(define-read-only (get-pending-payment (collaborator principal))
    (ok (default-to {amount: u0} (map-get? pending-payments {collaborator: collaborator})))
)

;; Private functions

;; Helper to get share value from collaborator tuple
(define-private (get-share (entry {collaborator: principal, share: uint}))
    (get share entry)
)

;; Helper to distribute payment to a collaborator
(define-private (distribute-payment (entry {collaborator: principal, share: uint}) (payment-amount uint))
    (let
        ((current-pending (default-to {amount: u0} 
            (map-get? pending-payments {collaborator: (get collaborator entry)}))))
        
        (map-set pending-payments
            {collaborator: (get collaborator entry)}
            {amount: (+ (get amount current-pending) (/ (* payment-amount (get share entry)) u100))})
        
        true
    )
)

