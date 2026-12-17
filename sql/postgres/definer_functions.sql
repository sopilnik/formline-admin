-- One line per function that runs with its definer's rights:
-- `definer <schema>.<name>(<arguments>) owner <role> search_path <value|not set>`; `not set` is the finding: a
-- definer function needs a fixed (empty) search path. Every definer function is listed, so that the owner shows in the baseline.
-- The file sets the search path to pg_catalog for its session, so that the bytes do not depend on the
-- caller's settings, and runs quietly, so that no command tag reaches the output. It writes nothing.
\set QUIET on
set search_path = pg_catalog;

select
    pg_catalog.concat_ws(
        ' ',
        'definer',
        pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(p.proname) || '(' || pg_catalog.pg_get_function_identity_arguments(p.oid) || ')',
        'owner',
        pg_catalog.quote_ident(pg_catalog.pg_get_userbyid(p.proowner)),
        'search_path',
        coalesce(
            (
                select pg_catalog.substr(s.setting, pg_catalog.length('search_path=') + 1)
                from pg_catalog.unnest(p.proconfig) as s (setting)
                where s.setting like 'search_path=%'
            ),
            'not set'
        )
    ) collate "C" as line
from pg_catalog.pg_proc as p
inner join pg_catalog.pg_namespace as n on p.pronamespace = n.oid
where
    p.prosecdef and n.nspname !~ '^pg_' and n.nspname <> 'information_schema'
    and not exists (
        select 1 from pg_catalog.pg_depend as d
        where d.classid = 'pg_catalog.pg_proc'::pg_catalog.regclass and d.objid = p.oid and d.deptype = 'e'
    )
order by line;
