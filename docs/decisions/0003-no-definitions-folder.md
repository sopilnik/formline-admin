# 0003 Functions and policies live in the migrations

Status: accepted

## Context
The SQL sits in `src/server/db/migrations/`, numbered `0001` to `0018` and applied in order by `scripts/migrate.ts`
(each file once, recorded in `fa.schema_migrations`). The functions, the row-level policies and the grants are written
there too: a function that changes is redefined with `create or replace function` in the next migration, which says in
its header what it keeps from the earlier one; when the signature changes, that migration drops the function and creates
it again, as `0016` does. There is no folder of definition files that is applied on its own, and the repository has no
tool that turns such a folder into migrations.

## Decision
The check that runs every definition file through the PostgreSQL client, one file at a time, is not part of the checks
before each commit while no definitions folder exists. Those checks still build the database from empty with the
migrations, and the function checker runs over every function that build produces.

## Alternatives
Moving every function, policy and grant out of the migrations into definition files means rewriting eighteen applied
migrations or splitting them from their history, and choosing a way to apply the definitions again after each change.

## Consequences
A function's current text is the last migration that defines it, found by searching the migrations. The definition
check returns with the first definitions file.
