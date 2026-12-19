-- One line per object: `without_test <kind> <schema>.<object>`.
-- A catalog cannot see test files, so the file reads the names of the `<schema>.<object>.sql` test files into the psql
-- variable `tested` with a backtick command: those at any depth below the folder the `TESTS` environment variable
-- names or, when it is unset, below every outermost folder or link named `tests` under the folder psql runs in,
-- `node_modules` left out, as the gate's test item runs them; a missing folder is an empty list, so every object is
-- listed. The object is the function, the trigger, the policy or the check constraint.
-- Every check constraint counts as logic; a plain declaration is not a check.
-- The file sets the search path to pg_catalog for its session, so that the bytes do not depend on the
-- caller's settings, and runs quietly, so that no command tag reaches the output. It writes nothing.
\set QUIET on
set search_path = pg_catalog;

\set tested `if [ -n "${TESTS:-}" ]; then find "${TESTS}/" -name '*.sql'; else find . -name node_modules -prune -o -name tests \( -type d -o -type l \) -print -prune | while IFS= read -r folder; do find "${folder}/" -name '*.sql'; done; fi 2>/dev/null | sed -n 's|^.*/||; s/\.sql$//p'`

with tested as (
    select pg_catalog.unnest(pg_catalog.string_to_array(:'tested', E'\n')) as name
),

own_schemas as (
    select
        oid,
        nspname
    from pg_catalog.pg_namespace
    where nspname !~ '^pg_' and nspname <> 'information_schema'
),

objects as (
    select
        'function' as kind,
        n.nspname || '.' || p.proname as object_name,
        pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(p.proname) as shown_name
    from pg_catalog.pg_proc as p
    inner join own_schemas as n on p.pronamespace = n.oid
    where
        p.prokind in ('f', 'p')
        and not exists (
            select 1 from pg_catalog.pg_depend as d
            where d.classid = 'pg_catalog.pg_proc'::pg_catalog.regclass and d.objid = p.oid and d.deptype = 'e'
        )
    union all
    select
        'trigger',
        n.nspname || '.' || g.tgname,
        pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(g.tgname)
    from pg_catalog.pg_trigger as g
    inner join pg_catalog.pg_class as c on g.tgrelid = c.oid
    inner join own_schemas as n on c.relnamespace = n.oid
    where not g.tgisinternal
    union all
    select
        'policy',
        n.nspname || '.' || p.polname,
        pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(p.polname)
    from pg_catalog.pg_policy as p
    inner join pg_catalog.pg_class as c on p.polrelid = c.oid
    inner join own_schemas as n on c.relnamespace = n.oid
    union all
    select
        'check constraint',
        n.nspname || '.' || k.conname,
        pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(k.conname)
    from pg_catalog.pg_constraint as k
    inner join own_schemas as n on k.connamespace = n.oid
    where k.contype in ('c', 'x')
)

select line
from (
    select distinct pg_catalog.concat_ws(' ', 'without_test', kind, shown_name) as line
    from objects
    where object_name not in (select name from tested)
) as untested
order by line collate "C";
