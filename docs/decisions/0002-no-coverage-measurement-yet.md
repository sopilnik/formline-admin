# 0002 No coverage measurement yet

Status: accepted

## Context
`package.json` has no `test:coverage` script and lists no coverage provider. `pnpm test` runs the unit tests with
Vitest, `pnpm test:int` runs the integration tests against a real PostgreSQL, and `pnpm test:e2e` runs the browser
tests. Nothing reports how much of the code any of them reaches, so no coverage figure exists for the repository.

## Decision
No coverage command runs in the checks before each commit until the repository has one. Adding a provider, a script
that writes an `lcov` report and a JUnit report, and a floor is a task of its own.

## Alternatives
Taking the provider and a threshold in at the same time as the checks would set a number nobody has measured and fail
the first run for reasons unrelated to the change that brought it in.

## Consequences
A change can leave code untested without any check noticing. The unit, integration and end-to-end suites are the only
evidence of what is covered, so a change is read together with its tests. Adding the coverage check later records the
first measured figure as its baseline.
