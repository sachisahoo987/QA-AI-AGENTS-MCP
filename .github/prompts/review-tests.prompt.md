---
agent: qa-test-reviewer
description: Review automated tests for correctness, coverage, flakiness and maintainability
argument-hint: test file or folder, optionally with the requirement or ticket
---

Review the automated tests in ${input:target:test file or folder, for example tests/login.spec.ts}.

Read the requirements and the application code they exercise before reporting, then give the
findings by severity, what is covered well, the coverage gaps and an overall assessment.
