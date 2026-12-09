---
agent: database-test-agent
description: Verify schema, constraints and persistence in a test database
argument-hint: table, migration or feature
---

Verify the database behavior of ${input:target:table, migration or feature}.

Confirm the database is a dedicated test database first, prefer read-only checks, and report
what was verified, how, and any cleanup.
