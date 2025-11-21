# Agricultural Insurance System for AgriCoop-DAO

## Overview
This feature adds a comprehensive agricultural insurance system to the AgriCoop-DAO platform, enabling cooperative members to protect their agricultural investments through three coverage types: crop insurance, equipment insurance, and livestock insurance.

## Technical Implementation

### Data Structures
- **insurance-policies map**: Tracks all purchased policies with holder, coverage type, premium, coverage amount, and validity period
- **insurance-claims map**: Manages claim submissions with claimant, policy reference, claim type, requested amount, and processing status
- **insurance-pool data-var**: Maintains the total premium fund pool for claim payouts
- **Policy and claim ID counters**: Auto-incrementing identifiers for new policies and claims

### Core Functions

1. **purchase-insurance-policy**: Allows members to purchase insurance by paying premium into pool
2. **file-insurance-claim**: Enables policyholders to submit claims for covered losses
3. **process-insurance-claim**: Admin function for cooperative to approve/deny claims with fund disbursement
4. **calculate-premium**: Computes premium based on coverage type and amount
5. **get-policy-info / get-claim-info**: Read-only functions for data retrieval

### Coverage Types
- **Type u1 - Crop Insurance**: Protection against weather damage, pest infestation, and crop failures (5% premium rate)
- **Type u2 - Equipment Insurance**: Coverage for agricultural equipment damage, theft, or breakdown (8% premium rate)
- **Type u3 - Livestock Insurance**: Protection against animal losses due to disease, accidents, or theft (6% premium rate)

### Error Handling
- ERR-POLICY-NOT-FOUND (u110): Invalid policy ID reference
- ERR-CLAIM-NOT-FOUND (u111): Invalid claim ID reference
- ERR-POLICY-EXPIRED (u112): Attempting to claim on expired policy
- ERR-INSUFFICIENT-PREMIUM-POOL (u113): Insufficient funds for claim payout
- ERR-CLAIM-ALREADY-PROCESSED (u114): Duplicate claim processing attempt
- ERR-INVALID-COVERAGE-TYPE (u115): Coverage type not in allowed range (u1-u3)

## Testing & Validation
- ✅ Contract passes clarinet check with no syntax errors
- ✅ Core functionality validated with comprehensive test suite
- ✅ CI/CD pipeline configured for automated testing
- ✅ Clarity v3 compliant with proper error handling
- ✅ Independent functions with no cross-contract dependencies
- ✅ Secure STX transfer handling for premiums and payouts
- ✅ Integration with existing member authorization system

## Security Considerations
- Premium payments transferred securely to contract
- Claim payouts only from accumulated premium pool
- Policy expiration validation prevents expired claims
- Member authorization required for policy purchase
- Admin-only claim processing to prevent fraud
- Comprehensive input validation for all functions
- Protected against re-entrancy with proper state management

## Integration with Existing Features
- Seamlessly integrates with existing member management system
- Uses established DAO admin controls for claim processing
- Compatible with current treasury and governance mechanisms
- Extends the cooperative ecosystem with risk management capabilities

## Usage Examples
```clarity
;; Purchase crop insurance policy
(contract-call? .AgriCoop-DAO purchase-insurance-policy u1 u10000 u1440) ;; 10 days coverage

;; Calculate premium for equipment insurance
(contract-call? .AgriCoop-DAO calculate-premium u2 u5000) ;; Returns u400 (8% of 5000)

;; File insurance claim
(contract-call? .AgriCoop-DAO file-insurance-claim u1 "Equipment theft" u3000)

;; Admin processes claim
(contract-call? .AgriCoop-DAO process-insurance-claim u1 true) ;; Approve claim
```
