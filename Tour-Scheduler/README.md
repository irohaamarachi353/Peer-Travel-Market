# TravelConnect: Peer-to-Peer Travel Marketplace Contract

## Overview

TravelConnect is a blockchain-based platform that enables travelers to discover and book authentic local experiences directly from hosts. The smart contract handles experience listings, bookings, payments with escrow functionality, reputation tracking, and decentralized governance.

## Features

- **Experience Listings**: Hosts can create and manage travel experience offerings
- **Booking Management**: Complete booking lifecycle from creation to completion
- **Reputation System**: Reviews and ratings for both experiences and hosts
- **Escrow Payments**: Secure payment handling with platform fees
- **Availability Tracking**: Date-based capacity management
- **Host Profiles**: Verified host accounts with performance metrics
- **Platform Governance**: Admin controls for moderation and fee management

## Contract Architecture

### Data Structures

**Experiences**
- Host information and contact details
- Experience details (title, description, location, category)
- Pricing and capacity constraints
- Status tracking and performance metrics
- Ratings and review aggregations

**Bookings**
- Guest and experience references
- Booking details (guest count, total price, scheduled date)
- Status workflow tracking
- Timestamp records

**Reviews**
- Rating values (1-5 scale)
- Review text and metadata
- Booking verification linkage

**Host Profiles**
- Display information and biography
- Experience and completion counts
- Overall rating calculations
- Verification status

**Availability**
- Date-based capacity tracking
- Dynamic spot management

## Status Codes

### Experience Status
- `status-active` (1): Available for booking
- `status-inactive` (2): Temporarily unavailable
- `status-suspended` (3): Administratively suspended

### Booking Status
- `booking-pending` (1): Awaiting host confirmation
- `booking-confirmed` (2): Confirmed by host
- `booking-completed` (3): Experience completed
- `booking-cancelled` (4): Cancelled by guest
- `booking-refunded` (5): Payment refunded

## Error Codes

- `ERR-UNAUTHORIZED-ACCESS` (100): Admin-only function called by non-admin
- `ERR-RESOURCE-NOT-FOUND` (101): Requested resource does not exist
- `ERR-PERMISSION-DENIED` (102): User lacks permission for operation
- `ERR-INVALID-AMOUNT` (103): Invalid monetary or quantity value
- `ERR-ALREADY-EXISTS` (104): Resource already exists
- `ERR-INVALID-STATUS-TRANSITION` (105): Invalid status change attempted
- `ERR-CAPACITY-EXCEEDED` (106): Booking exceeds available capacity
- `ERR-DATE-PASSED` (107): Scheduled date has passed
- `ERR-RATING-OUT-OF-RANGE` (108): Rating not between 1-5
- `ERR-DUPLICATE-REVIEW` (109): User already reviewed experience
- `ERR-BOOKING-INCOMPLETE` (110): Booking not completed
- `ERR-INVALID-PARAMETER` (111): Invalid function parameter

## Core Functions

### Read-Only Functions

**get-experience-details**
```clarity
(get-experience-details (experience-id uint))
```
Returns complete details for a specific experience.

**get-booking-details**
```clarity
(get-booking-details (booking-id uint))
```
Returns booking information by ID.

**get-review**
```clarity
(get-review (experience-id uint) (reviewer-principal principal))
```
Returns a specific user's review for an experience.

**get-host-profile**
```clarity
(get-host-profile (host-principal principal))
```
Returns host profile information and statistics.

**get-availability**
```clarity
(get-availability (experience-id uint) (date-block uint))
```
Returns available spots for an experience on a specific date.

**get-platform-fee**
```clarity
(get-platform-fee)
```
Returns current platform commission rate in basis points.

**calculate-total-price**
```clarity
(calculate-total-price (base-price uint))
```
Calculates total price including platform fees.

**has-reviewed**
```clarity
(has-reviewed (experience-id uint) (guest-principal principal))
```
Checks if a guest has already reviewed an experience.

### Public Functions

#### Host Functions

**register-host**
```clarity
(register-host (display-name (string-ascii 100)) (bio (string-ascii 300)))
```
Creates a new host profile on the platform.

**create-experience**
```clarity
(create-experience 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (location (string-ascii 100))
  (price-per-guest uint)
  (maximum-guests uint)
  (duration-hours uint)
  (category (string-ascii 50)))
```
Lists a new experience on the marketplace.

**update-experience-status**
```clarity
(update-experience-status (experience-id uint) (new-status uint))
```
Changes the status of an experience (active/inactive/suspended).

**set-availability**
```clarity
(set-availability (experience-id uint) (date-block uint) (available-spots uint))
```
Sets available capacity for a specific date.

**confirm-booking**
```clarity
(confirm-booking (booking-id uint))
```
Host confirms a pending booking request.

**complete-booking**
```clarity
(complete-booking (booking-id uint))
```
Marks a booking as completed after the experience occurs.

#### Guest Functions

**book-experience**
```clarity
(book-experience (experience-id uint) (guest-count uint) (scheduled-block uint))
```
Creates a new booking request for an experience.

**cancel-booking**
```clarity
(cancel-booking (booking-id uint))
```
Cancels a pending or confirmed booking before the scheduled date.

**submit-review**
```clarity
(submit-review (experience-id uint) (booking-id uint) (rating-value uint) (review-text (string-ascii 500)))
```
Submits a review and rating for a completed booking.

#### Admin Functions

**update-platform-fee**
```clarity
(update-platform-fee (new-fee-basis-points uint))
```
Updates the platform commission rate (maximum 10%).

**verify-host**
```clarity
(verify-host (host-principal principal))
```
Marks a host as verified on the platform.

**suspend-experience**
```clarity
(suspend-experience (experience-id uint))
```
Administratively suspends an experience listing.

## Business Logic

### Booking Workflow

1. Guest calls `book-experience` with desired parameters
2. Contract validates availability and reserves capacity
3. Booking created in `booking-pending` status
4. Host calls `confirm-booking` to approve
5. Status changes to `booking-confirmed`
6. After experience occurs, host calls `complete-booking`
7. Status changes to `booking-completed`
8. Guest can then call `submit-review`

### Pricing

The platform uses basis points for fee calculation:
- Default fee: 250 basis points (2.5%)
- Maximum fee: 1000 basis points (10%)
- Total price = base price + (base price × fee / 10000)

### Rating System

- Reviews use a 1-5 star rating scale
- Experience ratings are calculated as average of all reviews
- Host ratings are updated with each new review
- Guests can only review completed bookings
- One review per guest per experience

### Availability Management

- Hosts set available spots for specific dates
- Bookings automatically reduce available capacity
- Cancellations restore capacity
- Default availability equals maximum guests if not explicitly set

## Security Considerations

- All state-changing functions include sender validation
- Hosts can only modify their own experiences
- Guests can only cancel their own bookings
- Reviews require completed bookings
- Admin functions protected by address verification
- Input validation on all parameters
- Status transitions enforce valid workflows

## Platform Configuration

- Default platform fee: 2.5% (250 basis points)
- Experience counter: Auto-incrementing from 0
- Booking counter: Auto-incrementing from 0
- Contract admin: Set at deployment