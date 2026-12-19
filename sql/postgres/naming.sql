-- One line per finding: `naming <kind> <object> <what>`.
-- A constraint on no column is expected to be named `<table>_check`.
-- Plural table names and the meaning of a name stay with the review; this checks the shapes a catalog can see.
-- The file sets the search path to pg_catalog for its session, so that the bytes do not depend on the
-- caller's settings, and runs quietly, so that no command tag reaches the output.
\set QUIET on
set search_path = pg_catalog;

with own_relations as (
    select
        c.oid,
        c.relkind,
        n.nspname as schema_name,
        c.relname as relation_name
    from pg_catalog.pg_class as c
    inner join pg_catalog.pg_namespace as n on c.relnamespace = n.oid
    where
        n.nspname !~ '^pg_' and n.nspname <> 'information_schema'
        and c.relkind in ('r', 'p', 'v', 'm', 'i', 'I')
        and not exists (
            select 1 from pg_catalog.pg_depend as d
            where d.classid = 'pg_catalog.pg_class'::pg_catalog.regclass and d.objid = c.oid and d.deptype = 'e'
        )
),

findings as (
    select
        'relation' as kind,
        pg_catalog.quote_ident(schema_name) || '.' || pg_catalog.quote_ident(relation_name) as object_name,
        'not snake_case' as what
    from own_relations
    where relation_name !~ '^[a-z][a-z0-9_]*$'
    union all
    select
        'column',
        pg_catalog.quote_ident(r.schema_name) || '.' || pg_catalog.quote_ident(r.relation_name) || '.' || pg_catalog.quote_ident(a.attname),
        'not snake_case'
    from own_relations as r
    inner join pg_catalog.pg_attribute as a on r.oid = a.attrelid
    where r.relkind in ('r', 'p', 'v', 'm') and a.attnum > 0 and not a.attisdropped and a.attname !~ '^[a-z][a-z0-9_]*$'
    union all
    select
        'column',
        pg_catalog.quote_ident(r.schema_name) || '.' || pg_catalog.quote_ident(r.relation_name) || '.' || pg_catalog.quote_ident(a.attname),
        'boolean without is_ or has_'
    from own_relations as r
    inner join pg_catalog.pg_attribute as a on r.oid = a.attrelid
    where
        r.relkind in ('r', 'p') and a.attnum > 0 and not a.attisdropped
        and a.atttypid = 'pg_catalog.bool'::pg_catalog.regtype and a.attname !~ '^(is|has)_'
    union all
    select
        'column',
        pg_catalog.quote_ident(r.schema_name) || '.' || pg_catalog.quote_ident(r.relation_name) || '.' || pg_catalog.quote_ident(a.attname),
        'instant without _at'
    from own_relations as r
    inner join pg_catalog.pg_attribute as a on r.oid = a.attrelid
    where
        r.relkind in ('r', 'p') and a.attnum > 0 and not a.attisdropped
        and a.atttypid in ('pg_catalog.timestamptz'::pg_catalog.regtype, 'pg_catalog.timestamp'::pg_catalog.regtype)
        and a.attname !~ '_at$'
    union all
    select
        'foreign key column',
        pg_catalog.quote_ident(r.schema_name) || '.' || pg_catalog.quote_ident(r.relation_name) || '.' || pg_catalog.quote_ident(a.attname),
        'not <referenced table singular>_id'
    from own_relations as r
    inner join pg_catalog.pg_constraint as k on r.oid = k.conrelid and k.contype = 'f' and array_length(k.conkey, 1) = 1
    inner join pg_catalog.pg_class as t on k.confrelid = t.oid
    inner join pg_catalog.pg_attribute as a on r.oid = a.attrelid and a.attnum = k.conkey[1]
    where
        a.attname <> regexp_replace(regexp_replace(t.relname, 'ies$', 'y'), 's$', '') || '_id'
        and a.attname !~ ('_' || regexp_replace(regexp_replace(t.relname, 'ies$', 'y'), 's$', '') || '_id$')
    union all
    select
        'constraint',
        pg_catalog.quote_ident(r.schema_name) || '.' || pg_catalog.quote_ident(k.conname),
        'not <table>_<columns>_<pkey|fkey|key|check>'
    from own_relations as r
    inner join pg_catalog.pg_constraint as k on r.oid = k.conrelid and k.contype in ('p', 'f', 'u', 'c')
    where
        k.conname is distinct from r.relation_name || coalesce('_' || (
            select string_agg(a.attname, '_' order by u.ord)
            from unnest(k.conkey) with ordinality as u (attnum, ord)
            inner join pg_catalog.pg_attribute as a on k.conrelid = a.attrelid and a.attnum = u.attnum
        ), '') || '_' || case k.contype when 'p' then 'pkey' when 'f' then 'fkey' when 'u' then 'key' else 'check' end
    union all
    select
        'index',
        pg_catalog.quote_ident(r.schema_name) || '.' || pg_catalog.quote_ident(r.relation_name),
        'not <table>_<columns>_idx'
    from own_relations as r
    inner join pg_catalog.pg_index as i on r.oid = i.indexrelid
    inner join pg_catalog.pg_class as t on i.indrelid = t.oid
    where
        r.relkind in ('i', 'I') and 0 <> all (i.indkey::int2[])
        and not exists (select 1 from pg_catalog.pg_constraint as k where k.conindid = i.indexrelid)
        and r.relation_name is distinct from t.relname || coalesce('_' || (
            select string_agg(a.attname, '_' order by u.ord)
            from unnest(i.indkey::int2[]) with ordinality as u (attnum, ord)
            inner join pg_catalog.pg_attribute as a on i.indrelid = a.attrelid and a.attnum = u.attnum
        ), '') || '_idx'
    union all
    select
        'trigger',
        pg_catalog.quote_ident(r.schema_name) || '.' || pg_catalog.quote_ident(r.relation_name) || '.' || pg_catalog.quote_ident(g.tgname),
        'not <table>_<nn>_<purpose>_trg'
    from own_relations as r
    inner join pg_catalog.pg_trigger as g on r.oid = g.tgrelid
    where not g.tgisinternal and g.tgname !~ ('^' || r.relation_name || '_[0-9]{2}_[a-z0-9_]+_trg$')
    union all
    select
        'policy',
        pg_catalog.quote_ident(r.schema_name) || '.' || pg_catalog.quote_ident(r.relation_name) || '.' || pg_catalog.quote_ident(p.polname),
        'not <table>_<role>_<operation>'
    from own_relations as r
    inner join pg_catalog.pg_policy as p on r.oid = p.polrelid
    where p.polname !~ ('^' || r.relation_name || '_.+_(select|insert|update|delete|all)$')
)

select concat_ws(' ', 'naming', kind, object_name, what) collate "C" as line
from findings
order by line;
