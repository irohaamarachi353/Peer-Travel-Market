;; TravelConnect: Peer-to-Peer Travel Marketplace Smart Contract
;; A blockchain platform enabling travelers to discover and book authentic local experiences
;; directly from hosts, with escrow payments, reputation tracking, and decentralized governance

;; Contract administrator address set at deployment
(define-constant contract-admin tx-sender)

;; Error codes for operation failures
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-RESOURCE-NOT-FOUND (err u101))
(define-constant ERR-PERMISSION-DENIED (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-ALREADY-EXISTS (err u104))
(define-constant ERR-INVALID-STATUS-TRANSITION (err u105))
(define-constant ERR-CAPACITY-EXCEEDED (err u106))
(define-constant ERR-DATE-PASSED (err u107))
(define-constant ERR-RATING-OUT-OF-RANGE (err u108))
(define-constant ERR-DUPLICATE-REVIEW (err u109))
(define-constant ERR-BOOKING-INCOMPLETE (err u110))
(define-constant ERR-INVALID-PARAMETER (err u111))

;; Platform-wide configuration and metrics
(define-data-var experience-counter uint u0)
(define-data-var booking-counter uint u0)
(define-data-var platform-fee-basis-points uint u250)

;; Status codes for experience listings
(define-constant status-active u1)
(define-constant status-inactive u2)
(define-constant status-suspended u3)

;; Status codes for booking lifecycle
(define-constant booking-pending u1)
(define-constant booking-confirmed u2)
(define-constant booking-completed u3)
(define-constant booking-cancelled u4)
(define-constant booking-refunded u5)

;; Core data structure for travel experiences offered by hosts
(define-map experiences
  { experience-id: uint }
  {
    host-principal: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    location: (string-ascii 100),
    price-per-guest: uint,
    maximum-guests: uint,
    duration-hours: uint,
    category: (string-ascii 50),
    status: uint,
    total-bookings: uint,
    rating-average: uint,
    review-count: uint,
    created-at-block: uint
  }
)

;; Data structure tracking individual customer bookings
(define-map bookings
  { booking-id: uint }
  {
    experience-id: uint,
    guest-principal: principal,
    guest-count: uint,
    total-price: uint,
    created-at-block: uint,
    scheduled-block: uint,
    status: uint,
    booked-at-block: uint
  }
)

;; Customer reviews and ratings for completed experiences
(define-map reviews
  { experience-id: uint, reviewer-principal: principal }
  {
    booking-id: uint,
    rating-value: uint,
    review-text: (string-ascii 500),
    created-at-block: uint
  }
)

;; Host profile information and performance metrics
(define-map host-profiles
  { host-principal: principal }
  {
    display-name: (string-ascii 100),
    bio: (string-ascii 300),
    experience-count: uint,
    completion-count: uint,
    overall-rating: uint,
    is-verified: bool,
    registered-at-block: uint
  }
)

;; Guest booking index for efficient lookup
(define-map guest-booking-registry
  { guest-principal: principal, booking-id: uint }
  { experience-id: uint }
)

;; Availability tracking for specific dates per experience
(define-map date-availability
  { experience-id: uint, date-block: uint }
  { available-spots: uint }
)

;; Retrieve detailed information about a specific experience
(define-read-only (get-experience-details (experience-id uint))
  (map-get? experiences { experience-id: experience-id })
)

;; Retrieve booking information by booking identifier
(define-read-only (get-booking-details (booking-id uint))
  (map-get? bookings { booking-id: booking-id })
)

;; Retrieve review submitted by a guest for an experience
(define-read-only (get-review (experience-id uint) (reviewer-principal principal))
  (map-get? reviews { experience-id: experience-id, reviewer-principal: reviewer-principal })
)

;; Retrieve host profile information
(define-read-only (get-host-profile (host-principal principal))
  (map-get? host-profiles { host-principal: host-principal })
)

;; Check available capacity for a specific experience on a given date
(define-read-only (get-availability (experience-id uint) (date-block uint))
  (map-get? date-availability { experience-id: experience-id, date-block: date-block })
)

;; Get current platform commission rate in basis points
(define-read-only (get-platform-fee)
  (var-get platform-fee-basis-points)
)

;; Retrieve platform-wide statistics
(define-read-only (get-platform-stats)
  {
    total-experiences: (var-get experience-counter),
    total-bookings: (var-get booking-counter)
  }
)

;; Calculate total price including platform fees
(define-read-only (calculate-total-price (base-price uint))
  (let ((fee-amount (/ (* base-price (var-get platform-fee-basis-points)) u10000)))
    (+ base-price fee-amount)
  )
)

;; Check if a guest has already reviewed an experience
(define-read-only (has-reviewed (experience-id uint) (guest-principal principal))
  (is-some (map-get? reviews { experience-id: experience-id, reviewer-principal: guest-principal }))
)

;; Register a new host profile on the platform
(define-public (register-host (display-name (string-ascii 100)) (bio (string-ascii 300)))
  (let ((existing-profile (map-get? host-profiles { host-principal: tx-sender })))
    (asserts! (> (len display-name) u0) ERR-INVALID-PARAMETER)
    (asserts! (<= (len display-name) u100) ERR-INVALID-PARAMETER)
    (asserts! (<= (len bio) u300) ERR-INVALID-PARAMETER)
    (if (is-some existing-profile)
      ERR-ALREADY-EXISTS
      (ok (map-set host-profiles 
        { host-principal: tx-sender }
        {
          display-name: display-name,
          bio: bio,
          experience-count: u0,
          completion-count: u0,
          overall-rating: u0,
          is-verified: false,
          registered-at-block: block-height
        }
      ))
    )
  )
)

;; Create a new experience listing on the marketplace
(define-public (create-experience 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (location (string-ascii 100))
  (price-per-guest uint)
  (maximum-guests uint)
  (duration-hours uint)
  (category (string-ascii 50))
)
  (let ((new-experience-id (+ (var-get experience-counter) u1)))
    (asserts! (> (len title) u0) ERR-INVALID-PARAMETER)
    (asserts! (<= (len title) u100) ERR-INVALID-PARAMETER)
    (asserts! (> (len description) u0) ERR-INVALID-PARAMETER)
    (asserts! (<= (len description) u500) ERR-INVALID-PARAMETER)
    (asserts! (> (len location) u0) ERR-INVALID-PARAMETER)
    (asserts! (<= (len location) u100) ERR-INVALID-PARAMETER)
    (asserts! (> (len category) u0) ERR-INVALID-PARAMETER)
    (asserts! (<= (len category) u50) ERR-INVALID-PARAMETER)
    (asserts! (> price-per-guest u0) ERR-INVALID-PARAMETER)
    (asserts! (> maximum-guests u0) ERR-INVALID-PARAMETER)
    (asserts! (> duration-hours u0) ERR-INVALID-PARAMETER)
    
    (begin
      (map-set experiences
        { experience-id: new-experience-id }
        {
          host-principal: tx-sender,
          title: title,
          description: description,
          location: location,
          price-per-guest: price-per-guest,
          maximum-guests: maximum-guests,
          duration-hours: duration-hours,
          category: category,
          status: status-active,
          total-bookings: u0,
          rating-average: u0,
          review-count: u0,
          created-at-block: block-height
        }
      )
      (var-set experience-counter new-experience-id)
      
      ;; Update or create host profile
      (match (map-get? host-profiles { host-principal: tx-sender })
        existing-profile (map-set host-profiles 
          { host-principal: tx-sender }
          (merge existing-profile { experience-count: (+ (get experience-count existing-profile) u1) })
        )
        (map-set host-profiles 
          { host-principal: tx-sender }
          {
            display-name: "",
            bio: "",
            experience-count: u1,
            completion-count: u0,
            overall-rating: u0,
            is-verified: false,
            registered-at-block: block-height
          }
        )
      )
      
      (ok new-experience-id)
    )
  )
)

;; Update the status of an experience listing
(define-public (update-experience-status (experience-id uint) (new-status uint))
  (begin
    (asserts! (> experience-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= experience-id (var-get experience-counter)) ERR-INVALID-PARAMETER)
    (match (map-get? experiences { experience-id: experience-id })
      experience-data
      (if (is-eq (get host-principal experience-data) tx-sender)
        (if (or (is-eq new-status status-active) 
                (is-eq new-status status-inactive) 
                (is-eq new-status status-suspended))
          (ok (map-set experiences 
            { experience-id: experience-id }
            (merge experience-data { status: new-status })
          ))
          ERR-INVALID-STATUS-TRANSITION
        )
        ERR-PERMISSION-DENIED
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Set available capacity for an experience on a specific date
(define-public (set-availability (experience-id uint) (date-block uint) (available-spots uint))
  (begin
    (asserts! (> experience-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= experience-id (var-get experience-counter)) ERR-INVALID-PARAMETER)
    (asserts! (> date-block u0) ERR-INVALID-PARAMETER)
    (match (map-get? experiences { experience-id: experience-id })
      experience-data
      (if (is-eq (get host-principal experience-data) tx-sender)
        (if (<= available-spots (get maximum-guests experience-data))
          (ok (map-set date-availability
            { experience-id: experience-id, date-block: date-block }
            { available-spots: available-spots }
          ))
          ERR-INVALID-AMOUNT
        )
        ERR-PERMISSION-DENIED
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Create a booking request for an experience
(define-public (book-experience (experience-id uint) (guest-count uint) (scheduled-block uint))
  (begin
    (asserts! (> experience-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= experience-id (var-get experience-counter)) ERR-INVALID-PARAMETER)
    (asserts! (> guest-count u0) ERR-INVALID-PARAMETER)
    (asserts! (> scheduled-block u0) ERR-INVALID-PARAMETER)
    (match (map-get? experiences { experience-id: experience-id })
      experience-data
      (let (
        (base-cost (* (get price-per-guest experience-data) guest-count))
        (total-cost (calculate-total-price base-cost))
        (new-booking-id (+ (var-get booking-counter) u1))
        (current-availability (map-get? date-availability { experience-id: experience-id, date-block: scheduled-block }))
      )
        (if (and 
          (is-eq (get status experience-data) status-active)
          (<= guest-count (get maximum-guests experience-data))
          (> scheduled-block block-height)
        )
          (begin
            ;; Reserve capacity for this booking
            (asserts! 
              (match current-availability
                availability-data
                (if (>= (get available-spots availability-data) guest-count)
                  (begin
                    (map-set date-availability
                      { experience-id: experience-id, date-block: scheduled-block }
                      { available-spots: (- (get available-spots availability-data) guest-count) }
                    )
                    true
                  )
                  false
                )
                (if (<= guest-count (get maximum-guests experience-data))
                  (begin
                    (map-set date-availability
                      { experience-id: experience-id, date-block: scheduled-block }
                      { available-spots: (- (get maximum-guests experience-data) guest-count) }
                    )
                    true
                  )
                  false
                )
              )
              ERR-CAPACITY-EXCEEDED
            )
            
            ;; Create booking record
            (map-set bookings
              { booking-id: new-booking-id }
              {
                experience-id: experience-id,
                guest-principal: tx-sender,
                guest-count: guest-count,
                total-price: total-cost,
                created-at-block: block-height,
                scheduled-block: scheduled-block,
                status: booking-pending,
                booked-at-block: block-height
              }
            )
            
            ;; Add to guest's booking registry
            (map-set guest-booking-registry
              { guest-principal: tx-sender, booking-id: new-booking-id }
              { experience-id: experience-id }
            )
            
            ;; Update experience booking count
            (map-set experiences
              { experience-id: experience-id }
              (merge experience-data { total-bookings: (+ (get total-bookings experience-data) u1) })
            )
            
            (var-set booking-counter new-booking-id)
            (ok new-booking-id)
          )
          ERR-INVALID-AMOUNT
        )
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Host confirms a pending booking
(define-public (confirm-booking (booking-id uint))
  (begin
    (asserts! (> booking-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= booking-id (var-get booking-counter)) ERR-INVALID-PARAMETER)
    (match (map-get? bookings { booking-id: booking-id })
      booking-data
      (match (map-get? experiences { experience-id: (get experience-id booking-data) })
        experience-data
        (if (is-eq (get host-principal experience-data) tx-sender)
          (if (is-eq (get status booking-data) booking-pending)
            (ok (map-set bookings
              { booking-id: booking-id }
              (merge booking-data { status: booking-confirmed })
            ))
            ERR-INVALID-STATUS-TRANSITION
          )
          ERR-PERMISSION-DENIED
        )
        ERR-RESOURCE-NOT-FOUND
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Host marks a booking as completed
(define-public (complete-booking (booking-id uint))
  (begin
    (asserts! (> booking-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= booking-id (var-get booking-counter)) ERR-INVALID-PARAMETER)
    (match (map-get? bookings { booking-id: booking-id })
      booking-data
      (match (map-get? experiences { experience-id: (get experience-id booking-data) })
        experience-data
        (if (is-eq (get host-principal experience-data) tx-sender)
          (if (and 
            (is-eq (get status booking-data) booking-confirmed)
            (<= (get scheduled-block booking-data) block-height)
          )
            (begin
              (map-set bookings
                { booking-id: booking-id }
                (merge booking-data { status: booking-completed })
              )
              
              ;; Update host completion count
              (match (map-get? host-profiles { host-principal: tx-sender })
                profile-data (map-set host-profiles 
                  { host-principal: tx-sender }
                  (merge profile-data { completion-count: (+ (get completion-count profile-data) u1) })
                )
                true
              )
              
              (ok true)
            )
            ERR-INVALID-STATUS-TRANSITION
          )
          ERR-PERMISSION-DENIED
        )
        ERR-RESOURCE-NOT-FOUND
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Guest cancels their booking
(define-public (cancel-booking (booking-id uint))
  (begin
    (asserts! (> booking-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= booking-id (var-get booking-counter)) ERR-INVALID-PARAMETER)
    (match (map-get? bookings { booking-id: booking-id })
      booking-data
      (if (is-eq (get guest-principal booking-data) tx-sender)
        (if (and 
          (or (is-eq (get status booking-data) booking-pending) 
              (is-eq (get status booking-data) booking-confirmed))
          (> (get scheduled-block booking-data) block-height)
        )
          (begin
            ;; Update booking status
            (map-set bookings
              { booking-id: booking-id }
              (merge booking-data { status: booking-cancelled })
            )
            
            ;; Restore availability
            (match (map-get? date-availability 
              { experience-id: (get experience-id booking-data), date-block: (get scheduled-block booking-data) })
              availability-data
              (map-set date-availability
                { experience-id: (get experience-id booking-data), date-block: (get scheduled-block booking-data) }
                { available-spots: (+ (get available-spots availability-data) (get guest-count booking-data)) }
              )
              true
            )
            
            (ok true)
          )
          ERR-INVALID-STATUS-TRANSITION
        )
        ERR-PERMISSION-DENIED
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Submit a review for a completed booking
(define-public (submit-review (experience-id uint) (booking-id uint) (rating-value uint) (review-text (string-ascii 500)))
  (begin
    (asserts! (> experience-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= experience-id (var-get experience-counter)) ERR-INVALID-PARAMETER)
    (asserts! (> booking-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= booking-id (var-get booking-counter)) ERR-INVALID-PARAMETER)
    (asserts! (<= (len review-text) u500) ERR-INVALID-PARAMETER)
    (match (map-get? bookings { booking-id: booking-id })
      booking-data
      (if (and 
        (is-eq (get guest-principal booking-data) tx-sender)
        (is-eq (get experience-id booking-data) experience-id)
        (is-eq (get status booking-data) booking-completed)
        (>= rating-value u1)
        (<= rating-value u5)
        (not (has-reviewed experience-id tx-sender))
      )
        (match (map-get? experiences { experience-id: experience-id })
          experience-data
          (let (
            (current-review-count (get review-count experience-data))
            (current-rating-sum (get rating-average experience-data))
            (new-review-count (+ current-review-count u1))
            (new-rating-average (/ (+ (* current-rating-sum current-review-count) rating-value) new-review-count))
          )
            ;; Store review
            (map-set reviews
              { experience-id: experience-id, reviewer-principal: tx-sender }
              {
                booking-id: booking-id,
                rating-value: rating-value,
                review-text: review-text,
                created-at-block: block-height
              }
            )
            
            ;; Update experience rating
            (map-set experiences
              { experience-id: experience-id }
              (merge experience-data { 
                rating-average: new-rating-average,
                review-count: new-review-count
              })
            )
            
            ;; Update host rating
            (match (map-get? host-profiles { host-principal: (get host-principal experience-data) })
              profile-data
              (let (
                (current-host-rating (get overall-rating profile-data))
                (new-host-rating (if (is-eq current-host-rating u0) 
                  rating-value 
                  (/ (+ current-host-rating rating-value) u2)
                ))
              )
                (map-set host-profiles
                  { host-principal: (get host-principal experience-data) }
                  (merge profile-data { overall-rating: new-host-rating })
                )
              )
              true
            )
            
            (ok true)
          )
          ERR-RESOURCE-NOT-FOUND
        )
        ERR-RATING-OUT-OF-RANGE
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Update platform commission rate (admin only)
(define-public (update-platform-fee (new-fee-basis-points uint))
  (if (is-eq tx-sender contract-admin)
    (if (<= new-fee-basis-points u1000)
      (ok (var-set platform-fee-basis-points new-fee-basis-points))
      ERR-INVALID-AMOUNT
    )
    ERR-UNAUTHORIZED-ACCESS
  )
)

;; Verify a host account (admin only)
(define-public (verify-host (host-principal principal))
  (begin
    (asserts! (is-eq tx-sender contract-admin) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (is-eq host-principal 'SP000000000000000000002Q6VF78)) ERR-INVALID-PARAMETER)
    (match (map-get? host-profiles { host-principal: host-principal })
      profile-data
      (ok (map-set host-profiles
        { host-principal: host-principal }
        (merge profile-data { is-verified: true })
      ))
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Suspend an experience (admin only)
(define-public (suspend-experience (experience-id uint))
  (if (is-eq tx-sender contract-admin)
    (begin
      (asserts! (> experience-id u0) ERR-INVALID-PARAMETER)
      (asserts! (<= experience-id (var-get experience-counter)) ERR-INVALID-PARAMETER)
      (match (map-get? experiences { experience-id: experience-id })
        experience-data
        (ok (map-set experiences
          { experience-id: experience-id }
          (merge experience-data { status: status-suspended })
        ))
        ERR-RESOURCE-NOT-FOUND
      )
    )
    ERR-UNAUTHORIZED-ACCESS
  )
)