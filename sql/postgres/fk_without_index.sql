-- One line per foreign key: `fk_without_index <schema>.<table> <constraint>`.
-- A foreign key has an index when a valid, non-partial index starts with its columns in any order.
-- The file sets the search path to pg_catalog for its session, so that the bytes do not depend on the
-- caller's settings, and runs quietly, so that no command tag reaches the output.
\set QUIET on
set search_path = pg_catalog;

select
    concat_ws(' ', 'fk_without_index', pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(c.relname), pg_catalog.quote_ident(k.conname)) collate "C" as line
from pg_catalog.pg_constraint as k
inner join pg_catalog.pg_class as c on k.conrelid = c.oid
inner join pg_catalog.pg_namespace as n on c.relnamespace = n.oid
where
    k.contype = 'f' and n.nspname !~ '^pg_' and n.nspname <> 'information_schema'
    and not exists (
        select 1 from pg_catalog.pg_index as i
        where
            i.indrelid = k.conrelid and i.indisvalid and i.indpred is null
            and (i.indkey::int2[])[0:array_length(k.conkey, 1) - 1] @> k.conkey
            and k.conkey @> (i.indkey::int2[])[0:array_length(k.conkey, 1) - 1]
    )
order by line;
