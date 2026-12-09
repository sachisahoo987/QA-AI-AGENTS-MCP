# Lending domain checklist (loans and credit)

Used by the test reviewers when a BRD covers loans, mortgages, EMI, credit cards, BNPL,
overdrafts or collections. It lists what test cases in this domain **usually need**. It never
overrides the BRD: a gap is a finding only when the BRD (or a change request) defines the
behavior; otherwise raise it as a **question** for the BA.

Regulatory items are prompts to check the BRD's scope, **not legal advice**. Apply only the
jurisdiction the BRD states, and ask when it is not stated.

## 1. Product parameters: boundary-test every one the BRD defines

Loan amount (min/max), tenure (min/max, in months or days), interest rate (fixed, floating,
step-up), applicant age at application **and at maturity**, income, fees, LTV, DTI / FOIR,
credit score cut-offs, number of co-applicants or guarantors.

For each: exactly at the limit, one unit inside, one unit outside, zero, negative, empty,
non-numeric, too many decimals, maximum field length, and currency formatting.

## 2. Lifecycle coverage

| Stage | Typical test areas |
|---|---|
| Lead and application | eligibility pre-check, mandatory fields, document upload (type, size, corrupt file), save and resume, duplicate application for the same customer, co-applicant and guarantor flows |
| KYC / onboarding | identity and address verification, PAN/Aadhaar (India) or SSN/ID (US) format and validation, video KYC, sanctions and PEP screening hits, AML red flags, re-KYC, mismatch between name on documents |
| Credit assessment | bureau pull success, failure, timeout and *no-hit / thin file*; score bands; DTI/FOIR and LTV calculation; income verification; policy rules and deviations; manual underwriting queue |
| Decision | approve, reject, refer, counter-offer (lower amount or higher rate); **reasons communicated on rejection**; approval validity expiry |
| Offer and agreement | sanction letter content, disclosure documents, e-sign, consent capture, acceptance window, offer expiry |
| Disbursement | full and partial / tranche disbursement, bank account validation (penny drop), disbursement to third party (dealer, builder), failure and reversal, holiday and cut-off times, **no double disbursement** on retry or double click |
| Repayment | EMI schedule generation, mandate (NACH / ACH / standing instruction) registration and failure, payment on due date, early and late payment, partial payment, overpayment, payment reversal / bounce, bounce charges |
| Changes during the loan | prepayment / part-payment (reduce EMI vs reduce tenure), foreclosure quote and charges, rate reset for floating loans, tenure change, top-up, restructuring, moratorium, holiday or skip-EMI |
| Delinquency and collections | DPD (days past due) counting, bucket movement (for example 1-30, 31-60, 61-90, 90+), penal charges, NPA / non-performing classification and upgrade on full repayment, collection contact rules, settlement, write-off |
| Closure | final statement, excess refund, NOC / no-dues certificate, lien or charge release on collateral, reopening is impossible |

## 3. Calculations: recompute, never trust

- **EMI (reducing balance)**: `EMI = P × r × (1 + r)^n / ((1 + r)^n − 1)`, with `P` principal,
  `r` periodic rate (annual rate / 12 for monthly) and `n` number of instalments. Check that
  `r = 0` (interest-free) is handled: `EMI = P / n`.
- **Amortization schedule**: each instalment's interest = opening balance × periodic rate;
  principal = EMI − interest; closing balance = opening − principal. **Sum of principal parts
  = loan amount**; the last instalment absorbs rounding; the closing balance ends at exactly 0.
- **Flat rate vs reducing rate**: they give different interest totals; the BRD must say which.
- **Day-count convention**: 30/360, actual/365, actual/360, actual/actual; leap years
  (29 February, 366-day years); month-end dates (a loan disbursed on the 31st).
- **Broken-period / pre-EMI interest**: interest for the days between disbursement and the
  first EMI cycle.
- **Rounding**: per instalment vs on totals, to the paisa/cent or to the rupee/dollar,
  half-up vs half-even; displayed vs stored precision. The BRD must define it.
- **APR / effective rate** includes fees and charges; it differs from the nominal rate.
- **Payment allocation order** (for example charges → interest → principal) on partial payments.
- **Fees and taxes**: processing fee (flat or %, with min/max caps), GST/VAT on fees, stamp duty,
  insurance premium financed or deducted.
- **Floating rate reset**: new EMI or new tenure, effective date, mid-cycle resets.
- **Prepayment**: charge %, lock-in period, waiver rules (for example floating-rate loans to
  individuals), recalculated schedule.
- **Penal / late charges**: computed on the overdue amount only, not compounded unless the BRD
  says so, capped where the BRD says so.
- **DPD**: counted from the due date; behavior on holidays; partial payment does not reset DPD
  unless the BRD says so.

A test case that checks a calculated amount must state the inputs, the convention and the exact
expected value.

## 4. Controls and non-functional areas

- **Maker-checker** (four-eyes) for approvals, overrides, waivers and parameter changes; the same
  user cannot make and check.
- **Role-based access**: branch, credit, operations, collections, auditor; data visible only to
  permitted roles.
- **Audit trail** for every status change, override and manual edit: who, when, before/after.
- **Idempotency and concurrency**: retries, double submits, two users editing the same
  application, payment callbacks arriving twice or out of order.
- **Batch jobs**: end-of-day interest accrual, DPD update, due-date runs, rerun after failure
  without double posting.
- **Integrations**: bureau, KYC, payment gateway, core banking, e-sign, SMS/email; timeout,
  error and partial-failure handling.
- **Data protection**: masking of account numbers, IDs and phone numbers in UI, logs, exports
  and messages; consent and purpose limitation; retention.
- **Notifications**: content, timing and channel of every customer communication the BRD
  defines (sanction, disbursement, due reminder, bounce, closure).
- **Time zones and dates**: business date vs system date, cut-off times.

## 5. Regulatory prompts (check only for the BRD's jurisdiction)

**India (RBI)**: Key Fact Statement (KFS) with the all-in cost (APR) before the agreement;
fair practices code (reasons for rejection, transparency of charges); digital lending rules
(disbursal and repayment directly between the borrower's and the lender's accounts, cooling-off /
look-up period to exit without penalty); penal charges instead of penal interest, not
capitalised; prepayment charges on floating-rate loans to individuals; NPA classification at
more than 90 days overdue; return of original property documents after closure; KYC master
direction.

**United States**: TILA / Regulation Z disclosures (APR, finance charge, amount financed);
ECOA / Regulation B (no prohibited-basis decisions, adverse action notice with reasons);
FCRA (permissible purpose for bureau pulls, adverse action based on a consumer report);
SCRA (interest cap for servicemembers); state usury limits; UDAAP; for mortgages
RESPA / TRID timing.

**European Union / UK**: Consumer Credit Directive (pre-contract information, APR,
right of withdrawal, early repayment); creditworthiness assessment; GDPR; UK FCA
Consumer Duty and CONC.

**Everywhere**: AML / CFT and sanctions screening, KYC refresh, complaint handling, accessible
and plain-language customer communication.

## 6. Typical defects in lending test cases (look for them)

- Expected EMI or interest with no inputs, convention or rounding rule stated.
- Only the happy path for credit decisions; no reject, refer or bureau-failure case.
- Boundaries tested only inside the limit, never at or just outside it.
- Age checked at application but not at maturity.
- No leap-year, month-end or holiday case for schedules and due dates.
- No test that the schedule's principal parts sum to the loan amount.
- Partial payment and payment-reversal effects on DPD and allocation missing.
- No duplicate-disbursement or double-payment (idempotency) case.
- Regulatory disclosures checked for presence but not for content and timing.
- Real customer data, PAN/SSN or account numbers used as test data.
