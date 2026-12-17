# 0004 The database is tested through Vitest, not pgTAP

Status: accepted

## Context
The row-level rules, the sandbox functions, the housekeeping function and the Stripe ingest are tested by the
integration tests in `tests/int/`, which run under Vitest against a PostgreSQL 18 started by `pnpm db:up` (for example
`rls.test.ts`, `sandbox-create.test.ts`, `housekeeping.test.ts` and `schema-drift.test.ts`). The repository has no
pgTAP tests. The folders named `tests` that the SQL checks look in by default hold the migration fixtures of
`tests/int/fixtures` and `tests/db/init.sql`, which are not pgTAP files.

## Decision
The checks before each commit do not run a pgTAP runner until the first pgTAP test exists. When it does, the runner is
pointed at the folder that holds it alone, so that it does not read the migration fixtures.

## Alternatives
Rewriting the integration tests as pgTAP files would move tests that also exercise the application's own pool, the
pooler and the role check out of the place those pieces are set up.

## Consequences
The SQL objects are covered only as far as the integration tests reach them; no check lists database objects that have
no test. The pgTAP check returns together with the first pgTAP test.
