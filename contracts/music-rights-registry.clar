
;; music-rights-registry
;; Manages music rights and licensing information

(define-data-var contract-owner principal tx-sender)

;; Data structures
(define-map music-rights
    {song-id: uint}
    {
        title: (string-ascii 50),
        artist: principal,
        ipfs-hash: (string-ascii 64),
        license-type: (string-ascii 20),
        commercial-use: bool,
        registered: bool
    }
)

(define-map license-agreements
    {song-id: uint, licensee: principal}
    {
        start-date: uint,
        end-date: uint,
        terms: (string-ascii 100),
        active: bool
    }
)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-SONG-EXISTS (err u101))
(define-constant ERR-SONG-NOT-FOUND (err u102))
(define-constant ERR-LICENSE-EXISTS (err u103))
(define-constant ERR-LICENSE-NOT-FOUND (err u104))
(define-constant ERR-INVALID-DATE (err u105))
(define-constant ERR-NOT-REGISTERED (err u106))

;; Public functions

;; Register a new song
(define-public (register-song
    (song-id uint)
    (title (string-ascii 50))
    (ipfs-hash (string-ascii 64))
    (license-type (string-ascii 20))
    (commercial-use bool))
    (begin 
        (asserts! (is-none (map-get? music-rights {song-id: song-id})) ERR-SONG-EXISTS)
        
        (ok (map-set music-rights
            {song-id: song-id}
            {
                title: title,
                artist: tx-sender,
                ipfs-hash: ipfs-hash,
                license-type: license-type,
                commercial-use: commercial-use,
                registered: true
            }
        ))
    )
)

;; Update song registration
(define-public (update-song-details
    (song-id uint)
    (title (string-ascii 50))
    (ipfs-hash (string-ascii 64))
    (license-type (string-ascii 20))
    (commercial-use bool))
    (let
        ((song (unwrap! (map-get? music-rights {song-id: song-id}) ERR-SONG-NOT-FOUND)))
        
        (asserts! (is-eq tx-sender (get artist song)) ERR-NOT-AUTHORIZED)
        
        (ok (map-set music-rights
            {song-id: song-id}
            (merge song
                {
                    title: title,
                    ipfs-hash: ipfs-hash,
                    license-type: license-type,
                    commercial-use: commercial-use
                }
            )
        ))
    )
)

;; Create a new license agreement
(define-public (create-license-agreement
    (song-id uint)
    (licensee principal)
    (start-date uint)
    (end-date uint)
    (terms (string-ascii 100)))
    (let
        ((song (unwrap! (map-get? music-rights {song-id: song-id}) ERR-SONG-NOT-FOUND)))
        
        (asserts! (is-eq tx-sender (get artist song)) ERR-NOT-AUTHORIZED)
        (asserts! (get registered song) ERR-NOT-REGISTERED)
        (asserts! (> end-date start-date) ERR-INVALID-DATE)
        (asserts! (is-none (map-get? license-agreements {song-id: song-id, licensee: licensee})) ERR-LICENSE-EXISTS)
        
        (ok (map-set license-agreements
            {song-id: song-id, licensee: licensee}
            {
                start-date: start-date,
                end-date: end-date,
                terms: terms,
                active: true
            }
        ))
    )
)

;; Terminate a license agreement
(define-public (terminate-license
    (song-id uint)
    (licensee principal))
    (let
        ((license (unwrap! (map-get? license-agreements {song-id: song-id, licensee: licensee}) ERR-LICENSE-NOT-FOUND))
         (song (unwrap! (map-get? music-rights {song-id: song-id}) ERR-SONG-NOT-FOUND)))
        
        (asserts! (is-eq tx-sender (get artist song)) ERR-NOT-AUTHORIZED)
        
        (ok (map-set license-agreements
            {song-id: song-id, licensee: licensee}
            (merge license {active: false})
        ))
    )
)

;; Read-only functions

;; Get song details
(define-read-only (get-song-details (song-id uint))
    (ok (unwrap! (map-get? music-rights {song-id: song-id}) ERR-SONG-NOT-FOUND))
)

;; Get license agreement details
(define-read-only (get-license-details (song-id uint) (licensee principal))
    (ok (unwrap! (map-get? license-agreements {song-id: song-id, licensee: licensee}) ERR-LICENSE-NOT-FOUND))
)

;; Check if license is valid
(define-read-only (is-license-valid (song-id uint) (licensee principal))
    (let
        ((license (unwrap! (map-get? license-agreements {song-id: song-id, licensee: licensee}) ERR-LICENSE-NOT-FOUND)))
        
        (ok (get active license))
    )
)

;; Private functions


