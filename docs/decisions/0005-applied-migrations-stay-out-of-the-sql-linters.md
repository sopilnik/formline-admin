# 0005 The eighteen applied migrations stay out of the SQL linters

Status: accepted

## Context
`src/server/db/migrations/0001_base.sql` to `0018_sandbox_limit_before_lock.sql` have run on the live panel's database,
and `scripts/migrate.ts` records each file once in `fa.schema_migrations`. An applied migration is never edited; a
correction is the next file. Run over those eighteen files, the SQL linters report hits the files cannot be rewritten
for:
- sqlfluff, with the repository's `.sqlfluff`: 385 hits (layout 345, line length 21, references 16, and 3 of other
  kinds);
- squawk, with `.squawk.toml`: 58 hits (a column type `integer` where `bigint` is preferred 19, a missing
  `lock_timeout` 18, a missing `statement_timeout` 18, and 3 of other kinds).

## Decision
The eighteen files are listed in `.sqlfluffignore` and in `excluded_paths` of `.squawk.toml`. A new migration is not on
either list, so both linters read it from the first commit that adds it.

## Alternatives
Reformatting the applied files would change the text of migrations that already ran, so the files would no longer be
what the database was built from.

## Consequences
Style and lock-safety slips in the first eighteen files are not reported. The function checker still runs over every
function those migrations create, because it reads the built database and not the files. The two lists name exactly the
files `0001` to `0018`; nothing is added to them later.
