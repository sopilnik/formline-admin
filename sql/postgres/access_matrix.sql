-- The access matrix: `matrix <role|public> <kind> <schema>.<object> <privilege>` from the
-- ACLs of tables, views, sequences, functions, schemas and columns (no ACL: the owner's `acldefault`), and `matrix
-- <member> role <group> MEMBER` (`MEMBER_NOINHERIT` for `inherit false`). `pg_*` roles are left out.
-- The file sets the search path to pg_catalog for its session, so that the bytes do not depend on the
-- caller's settings, and runs quietly, so that no command tag reaches the output. It writes nothing.
\set QUIET on
set search_path = pg_catalog;

with acls as (
    select
        case c.relkind when 'S' then 'sequence' when 'v' then 'view' when 'm' then 'materialized view' else 'table' end as kind,
        pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(c.relname) as object_name,
        (coalesce(c.relacl, pg_catalog.acldefault((case c.relkind when 'S' then 's' else 'r' end)::"char", c.relowner))) as acl_items
    from pg_catalog.pg_class as c
    inner join pg_catalog.pg_namespace as n on c.relnamespace = n.oid
    where c.relkind in ('r', 'p', 'v', 'm', 'S') and n.nspname !~ '^pg_' and n.nspname <> 'information_schema'
    union all
    select
        'function',
        pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(p.proname) || '(' || pg_catalog.pg_get_function_identity_arguments(p.oid) || ')',
        (coalesce(p.proacl, pg_catalog.acldefault('f'::"char", p.proowner)))
    from pg_catalog.pg_proc as p
    inner join pg_catalog.pg_namespace as n on p.pronamespace = n.oid
    where p.prokind in ('f', 'p') and n.nspname !~ '^pg_' and n.nspname <> 'information_schema'
    union all
    select 'schema', pg_catalog.quote_ident(n.nspname), coalesce(n.nspacl, pg_catalog.acldefault('n'::"char", n.nspowner))
    from pg_catalog.pg_namespace as n
    where n.nspname !~ '^pg_' and n.nspname <> 'information_schema'
    union all
    select 'column', pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(c.relname) || '.' || pg_catalog.quote_ident(a.attname), a.attacl
    from pg_catalog.pg_attribute as a
    inner join pg_catalog.pg_class as c on a.attrelid = c.oid
    inner join pg_catalog.pg_namespace as n on c.relnamespace = n.oid
    where
        a.attacl is not null and a.attnum > 0 and not a.attisdropped
        and n.nspname !~ '^pg_' and n.nspname <> 'information_schema'
),

members as (
    select
        pg_catalog.concat_ws(
            ' ', 'matrix', pg_catalog.quote_ident(pg_catalog.pg_get_userbyid(m.member)), 'role', pg_catalog.quote_ident(pg_catalog.pg_get_userbyid(m.roleid)),
            case when m.inherit_option then 'MEMBER' else 'MEMBER_NOINHERIT' end) as line
    from pg_catalog.pg_auth_members as m
    where pg_catalog.pg_get_userbyid(m.member) !~ '^pg_' and pg_catalog.pg_get_userbyid(m.roleid) !~ '^pg_'
),

grants as (
    select
        pg_catalog.concat_ws(
            ' ', 'matrix',
            case e.grantee when 0 then 'public' else pg_catalog.quote_ident(pg_catalog.pg_get_userbyid(e.grantee)) end,
            a.kind, a.object_name, e.privilege_type
        ) as line
    from acls as a
    cross join lateral pg_catalog.aclexplode(a.acl_items) as e (grantor, grantee, privilege_type, is_grantable)
    where e.grantee = 0 or pg_catalog.pg_get_userbyid(e.grantee) !~ '^pg_'
)

select line collate "C" as line
from (select line from grants union all select line from members) as matrix
order by line;
