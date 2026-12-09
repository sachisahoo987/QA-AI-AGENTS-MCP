---
agent: test-case-reviewer
description: Validate test cases or scenarios against the signed-off BRD and write a review report with a traceability matrix
argument-hint: optional - BRD and test case files (default qa/requirements and qa/test-cases)
---

Review the test cases against the signed-off requirements.

- Requirements (BRD, sign-off, change requests): ${input:requirements:BRD file or folder (press Enter for qa/requirements)}
- Test cases or scenarios: ${input:testcases:test case file or folder (press Enter for qa/test-cases)}

If a value above is empty, use the default folder. Read every file whatever its format, tell me
which documents you are using and their sign-off status, then write docs/test-case-review.md and
docs/traceability-matrix.csv and summarize the coverage and the most severe findings here.
