-- What `public` and the anonymous role reach, one line per fact: `grant <kind>
-- <object> <privilege> to <public|role>` (tables, views, sequences, functions, schemas, columns; an empty function
-- ACL is `execute` for `public`; `via <anonymous>` marks a role it is a member of), `grant role <role> to <anonymous>`,
-- `owner <kind> <object> <role>`, and `default_privilege …` from `pg_default_acl`. An owner's own grants are not listed.
-- The anonymous role is the line `anonymous <role>` of `sql/roles.txt` in the folder psql runs in; without it `public`
-- is still checked and `not_checked public_grants no anonymous role named in sql/roles.txt` is printed; a missing role
-- prints `not_checked public_grants role <role> does not exist`.
-- The file sets the search path to pg_catalog for its session, so that the bytes do not depend on the
-- caller's settings, and runs quietly, so that no command tag reaches the output. It writes nothing.
\set QUIET on
set search_path = pg_catalog;

\set roles `cat sql/roles.txt 2>/dev/null`

with recursive anonymous as (
    select pg_catalog.split_part(line, ' ', 2) as name
    from pg_catalog.unnest(pg_catalog.string_to_array(:'roles', E'\n')) as roles (line)
    where pg_catalog.split_part(line, ' ', 1) = 'anonymous' and pg_catalog.split_part(line, ' ', 2) <> ''
),

reach (via_oid) as (
    select r.oid from pg_catalog.pg_roles as r inner join anonymous on r.rolname = anonymous.name
    union
    select m.roleid from reach inner join pg_catalog.pg_auth_members as m on reach.via_oid = m.member
),

objects as (
    select
        case c.relkind when 'S' then 'sequence' when 'v' then 'view' when 'm' then 'materialized view' else 'table' end as kind,
        pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(c.relname) as object_name,
        c.relowner as owner_oid,
        coalesce(c.relacl, pg_catalog.acldefault((case c.relkind when 'S' then 's' else 'r' end)::"char", c.relowner)) as acl_items
    from pg_catalog.pg_class as c
    inner join pg_catalog.pg_namespace as n on c.relnamespace = n.oid
    where c.relkind in ('r', 'p', 'v', 'm', 'S') and n.nspname !~ '^pg_' and n.nspname <> 'information_schema'
    union all
    select
        'function',
        pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(p.proname) || '(' || pg_catalog.pg_get_function_identity_arguments(p.oid) || ')',
        p.proowner, coalesce(p.proacl, pg_catalog.acldefault('f'::"char", p.proowner))
    from pg_catalog.pg_proc as p
    inner join pg_catalog.pg_namespace as n on p.pronamespace = n.oid
    where
        p.prokind in ('f', 'p') and n.nspname !~ '^pg_' and n.nspname <> 'information_schema'
        and not exists (
            select 1 from pg_catalog.pg_depend as d
            where d.classid = 'pg_catalog.pg_proc'::pg_catalog.regclass and d.objid = p.oid and d.deptype = 'e'
        )
    union all
    select 'schema', pg_catalog.quote_ident(n.nspname), n.nspowner, coalesce(n.nspacl, pg_catalog.acldefault('n'::"char", n.nspowner))
    from pg_catalog.pg_namespace as n
    where n.nspname !~ '^pg_' and n.nspname <> 'information_schema'
),

columns as (
    select 'column' as kind, pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(c.relname) || '.' || pg_catalog.quote_ident(a.attname) as object_name, c.relowner as owner_oid, a.attacl as acl_items
    from pg_catalog.pg_attribute as a
    inner join pg_catalog.pg_class as c on a.attrelid = c.oid
    inner join pg_catalog.pg_namespace as n on c.relnamespace = n.oid
    where
        a.attacl is not null and a.attnum > 0 and not a.attisdropped
        and n.nspname !~ '^pg_' and n.nspname <> 'information_schema'
),

findings as (
    select
        pg_catalog.concat_ws(
            ' ', 'grant', o.kind, o.object_name, e.privilege_type, 'to',
            case e.grantee when 0 then 'public' else pg_catalog.quote_ident(pg_catalog.pg_get_userbyid(e.grantee)) end,
            case when e.grantee <> 0 and e.grantee <> (
                select r.oid from pg_catalog.pg_roles as r inner join anonymous on r.rolname = anonymous.name
            ) then 'via ' || (select pg_catalog.quote_ident(name) from anonymous) end
        ) as line
    from (select * from objects union all select * from columns) as o
    cross join lateral pg_catalog.aclexplode(o.acl_items) as e (grantor, grantee, privilege_type, is_grantable)
    where e.grantee <> e.grantor and (e.grantee = 0 or e.grantee in (select via_oid from reach))
    union all
    select pg_catalog.concat_ws(' ', 'owner', o.kind, o.object_name, pg_catalog.quote_ident(pg_catalog.pg_get_userbyid(o.owner_oid)))
    from objects as o
    where o.owner_oid in (select via_oid from reach)
    union all
    select pg_catalog.concat_ws(' ', 'grant role', pg_catalog.quote_ident(pg_catalog.pg_get_userbyid(reach.via_oid)), 'to', pg_catalog.quote_ident(anonymous.name))
    from reach
    cross join anonymous
    where reach.via_oid <> (select r.oid from pg_catalog.pg_roles as r where r.rolname = anonymous.name)
    union all
    select
        pg_catalog.concat_ws(
            ' ', 'default_privilege',
            case d.defaclobjtype when 'r' then 'table' when 'S' then 'sequence' when 'f' then 'function' when 'n' then 'schema' else 'type' end,
            case d.defaclnamespace when 0 then 'in any schema' else 'in ' || (select pg_catalog.quote_ident(s.nspname) from pg_catalog.pg_namespace as s where s.oid = d.defaclnamespace) end,
            'by', pg_catalog.quote_ident(pg_catalog.pg_get_userbyid(d.defaclrole)), e.privilege_type, 'to',
            case e.grantee when 0 then 'public' else pg_catalog.quote_ident(pg_catalog.pg_get_userbyid(e.grantee)) end
        )
    from pg_catalog.pg_default_acl as d
    cross join lateral pg_catalog.aclexplode(d.defaclacl) as e (grantor, grantee, privilege_type, is_grantable)
    where e.grantee <> e.grantor and (e.grantee = 0 or e.grantee in (select via_oid from reach))
    union all
    select 'not_checked public_grants no anonymous role named in sql/roles.txt'
    where not exists (select 1 from anonymous)
    union all
    select 'not_checked public_grants role ' || pg_catalog.quote_ident(anonymous.name) || ' does not exist'
    from anonymous
    where not exists (select 1 from pg_catalog.pg_roles as r where r.rolname = anonymous.name)
)

select line collate "C" as line
from findings
order by line;
