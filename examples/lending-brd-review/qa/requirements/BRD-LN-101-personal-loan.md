# BRD-LN-101: Digital Personal Loan

| Item | Value |
|---|---|
| Version | 1.3 |
| Date | 2026-11-28 |
| Status | **Signed off** by Head of Retail Lending and Head of Compliance on 2026-11-28 |
| Jurisdiction | India (RBI-regulated lender) |
| Currency | INR, amounts to 2 decimals (paise) |

> Fictional sample for trying the QA agents. Not a real product.

## 1. Scope

Unsecured personal loans applied for and serviced in the mobile app.

## 2. Eligibility

- **FR-1** The applicant must be **21 to 58 years old** (inclusive) on the application date, and
  **not older than 60** on the date of the last EMI.
- **FR-2** Loan amount **INR 50,000 to 20,00,000** (inclusive). Tenure **12 to 60 months**
  (inclusive), in whole months.

## 3. Pricing and calculations

- **FR-3** Interest rate **12% per annum, fixed, reducing balance**, monthly instalments.
  `EMI = P × r × (1 + r)^n / ((1 + r)^n − 1)` with `r = 12% / 12`. EMI is rounded **half-up to
  2 decimals**; the **last EMI absorbs the rounding difference** so the balance ends at 0.00.
- **FR-4** Processing fee **2% of the loan amount, minimum INR 1,000, maximum INR 10,000**, plus
  **18% GST on the fee**. Fee and GST are **deducted from the disbursed amount**.

## 4. Credit decision

- **FR-5** Bureau score **≥ 700**: auto-approve. **650-699**: refer to an underwriter.
  **< 650**: reject. On rejection the app shows the **main reasons** for the decision.
  If the bureau does not respond within 30 seconds, the application is **referred**.
- **FR-6** FOIR (all monthly obligations including the new EMI ÷ net monthly income) must be
  **≤ 50%**.

## 5. Agreement and disbursement

- **FR-7** Before e-sign the app shows the **Key Fact Statement (KFS)** with the APR, all fees and
  the repayment schedule; the borrower must accept it explicitly.
- **FR-8** Money is disbursed only after e-sign **and** successful NACH mandate registration,
  to the borrower's verified bank account, **exactly once** per loan even if the request is
  retried.

## 6. Repayment and servicing

- **FR-9** Prepayment or foreclosure is allowed **after 6 EMIs have been paid**. Foreclosure
  charge: **4% of the outstanding principal + 18% GST**. A part-payment **reduces the tenure**;
  the EMI stays the same.
- **FR-10** A late EMI attracts a **penal charge of 2% per month on the overdue EMI amount**, not
  compounded and not added to the principal. DPD is counted from the EMI due date.

## 7. Controls

- **FR-11** Manual approval of referred applications needs **maker-checker**: the underwriter
  who recommends cannot approve.
- **FR-12** Every status change is recorded in an audit trail (user, time, old and new status).

---

# Change Request CR-7 (approved 2026-12-02)

**Changes FR-6:** the FOIR limit is raised from **50% to 55%**. Everything else is unchanged.
Approved by Head of Retail Lending and Head of Compliance.
