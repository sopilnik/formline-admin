-- One line per overload: `overload <schema>.<name>(<identity arguments>)`.
-- Every signature of a function name that has more than one in a schema is listed.
-- The file sets the search path to pg_catalog for its session, so that the bytes do not depend on the
-- caller's settings, and runs quietly, so that no command tag reaches the output.
\set QUIET on
set search_path = pg_catalog;

select
    concat_ws(' ', 'overload', pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(p.proname) || '(' || pg_catalog.pg_get_function_identity_arguments(p.oid) || ')') collate "C" as line
from pg_catalog.pg_proc as p
inner join pg_catalog.pg_namespace as n on p.pronamespace = n.oid
where
    n.nspname !~ '^pg_' and n.nspname <> 'information_schema' and p.prokind in ('f', 'p')
    and not exists (
        select 1 from pg_catalog.pg_depend as d
        where d.classid = 'pg_catalog.pg_proc'::pg_catalog.regclass and d.objid = p.oid and d.deptype = 'e'
    )
    and (
        select count(*) from pg_catalog.pg_proc as q
        where q.pronamespace = p.pronamespace and q.proname = p.proname and q.prokind in ('f', 'p')
    ) > 1
order by line;
