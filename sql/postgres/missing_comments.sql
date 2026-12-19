-- One line per object: `missing_comment <kind> <schema>.<object>`.
-- Tables, views, materialized views and functions; whether a column's name carries its meaning is left to the review.
-- The file sets the search path to pg_catalog for its session, so that the bytes do not depend on the
-- caller's settings, and runs quietly, so that no command tag reaches the output.
\set QUIET on
set search_path = pg_catalog;

select
    concat_ws(' ', 'missing_comment', kind, object_name) collate "C" as line
from (
    select
        case c.relkind when 'v' then 'view' when 'm' then 'materialized view' else 'table' end as kind,
        pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(c.relname) as object_name,
        pg_catalog.obj_description(c.oid, 'pg_class') as description,
        c.oid as object_oid,
        'pg_catalog.pg_class'::pg_catalog.regclass as catalog
    from pg_catalog.pg_class as c
    inner join pg_catalog.pg_namespace as n on c.relnamespace = n.oid
    where n.nspname !~ '^pg_' and n.nspname <> 'information_schema' and c.relkind in ('r', 'p', 'v', 'm')
    union all
    select
        'function',
        pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(p.proname) || '(' || pg_catalog.pg_get_function_identity_arguments(p.oid) || ')',
        pg_catalog.obj_description(p.oid, 'pg_proc'),
        p.oid,
        'pg_catalog.pg_proc'::pg_catalog.regclass
    from pg_catalog.pg_proc as p
    inner join pg_catalog.pg_namespace as n on p.pronamespace = n.oid
    where n.nspname !~ '^pg_' and n.nspname <> 'information_schema' and p.prokind in ('f', 'p')
) as objects
where
    description is null
    and not exists (
        select 1 from pg_catalog.pg_depend as d
        where d.classid = objects.catalog and d.objid = objects.object_oid and d.deptype = 'e'
    )
order by line;
