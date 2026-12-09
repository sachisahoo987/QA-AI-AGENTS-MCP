# Answer key: what a good review of this sample must find

Use it to check the test-case-reviewer (or a human reviewer). The sample BRD is
`qa/requirements/BRD-LN-101-personal-loan.md` (v1.3, signed off, with CR-7); the test cases are
`qa/test-cases/personal-loan-test-cases.csv`.

## Contradictions with the BRD (Defects)

| Test case | Expected finding |
|---|---|
| TC-02 | Age 59 is **outside** FR-1 (21-58): the expected result must be *rejected*. |
| TC-04 | EMI **18,888.89** is the flat-rate figure. FR-3 (reducing balance) gives **16,607.15** for INR 5,00,000 / 36 months / 12% (last EMI 16,607.38; total interest 97,857.63). Critical. |
| TC-05 | Fee is 2,000 **plus 18% GST = 2,360**, so the disbursed amount is **97,640.00**, not 98,000.00 (FR-4). |
| TC-08 | **Stale after CR-7**: FOIR 52% is now **within** the 55% limit, so the application must not be rejected for FOIR. |
| TC-11 | Foreclosure after 3 EMIs violates the **6-EMI lock-in** (FR-9); the expected result must be *not allowed*. |

## Weak test cases (quality)

- TC-07: "Rejection message is shown" does not check the **main reasons** FR-5 requires.
- TC-09: "KFS page works as expected" is not verifiable; must check APR, fees, schedule and explicit acceptance (FR-7).
- TC-10: "Amount credited" without the expected **net** amount after fee and GST.
- TC-12 duplicates TC-06.
- TC-13 uses PAN / account / IFSC values that look real: use clearly fictitious test data.

## Coverage gaps (missing test cases)

- FR-1: age 58 (last eligible), age 20, and **age at maturity above 60** (for example 57 with 60 months).
- FR-2: amount 49,999.99 / 20,00,000 / 20,00,000.01; tenure 11, 12, 60, 61 months; non-whole months.
- FR-3: last-EMI rounding adjustment; schedule principal sums to the loan amount.
- FR-4: fee **minimum** (loan 50,000 → fee 1,000) and **maximum** cap (loan 8,00,000 → fee 10,000 + GST 1,800 = 11,800; net 7,88,200.00).
- FR-5: score boundaries **649 / 650 / 699 / 700**; refer band; **bureau timeout → refer**.
- FR-6 (after CR-7): FOIR exactly **55%** accepted, **55.01%** rejected.
- FR-8: NACH failure blocks disbursement; **retry does not disburse twice**.
- FR-9: foreclosure **charge 4% + GST** amount; foreclosure after exactly 6 EMIs; part-payment **reduces tenure, EMI unchanged**.
- FR-10: penal charge 2% per month on the overdue EMI only, **not compounded**; DPD count.
- FR-11: **maker-checker** (same user cannot recommend and approve).
- FR-12: audit trail entries for status changes.

## Expected summary

About 12 requirements; FR-10, FR-11 and FR-12 have **no** test case; FR-6's only test is stale.
The verdict should be **not ready**: Critical contradictions in TC-04 and gaps on regulatory or
financial requirements.
