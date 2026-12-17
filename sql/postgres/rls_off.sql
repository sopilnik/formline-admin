-- `rls_off <schema>.<table> <role> <why>` for each table that a named role reaches
-- with no row-level rule applied: why is `off` (not enabled), `owner` (enabled, not forced, the role or a role it is a
-- member of owns it) or `bypass` (BYPASSRLS or superuser, own or through membership). Reach is ownership, `public`,
-- table and column grants and every membership, with or without inheritance (`set role`).
-- Roles: the lines `client <role>` and `anonymous <role>` of `sql/roles.txt` in the folder psql runs in. With no client
-- line it prints `not_checked rls_off no client role named in sql/roles.txt`; a missing role, `not_checked rls_off
-- role <role> does not exist`; never an empty result for «could not look».
-- The file sets the search path to pg_catalog for its session, so that the bytes do not depend on the
-- caller's settings, and runs quietly, so that no command tag reaches the output. It writes nothing.
\set QUIET on
set search_path = pg_catalog;

\set roles `cat sql/roles.txt 2>/dev/null`

with recursive named as (
    select pg_catalog.split_part(line, ' ', 1) as kind, pg_catalog.split_part(line, ' ', 2) as name
    from pg_catalog.unnest(pg_catalog.string_to_array(:'roles', E'\n')) as roles (line)
    where pg_catalog.split_part(line, ' ', 1) in ('client', 'anonymous') and pg_catalog.split_part(line, ' ', 2) <> ''
),

reach (role_oid, via_oid) as (
    select r.oid, r.oid
    from pg_catalog.pg_roles as r
    inner join named on r.rolname = named.name
    union
    select reach.role_oid, m.roleid
    from reach
    inner join pg_catalog.pg_auth_members as m on reach.via_oid = m.member
),

findings as (
    select pg_catalog.concat_ws(' ', 'rls_off', pg_catalog.quote_ident(n.nspname) || '.' || pg_catalog.quote_ident(c.relname), pg_catalog.quote_ident(r.rolname), w.why) as line
    from pg_catalog.pg_class as c
    inner join pg_catalog.pg_namespace as n on c.relnamespace = n.oid
    cross join (select distinct role_oid from reach) as ro
    inner join pg_catalog.pg_roles as r on ro.role_oid = r.oid
    cross join lateral (
        select
            case
                when not c.relrowsecurity then 'off'
                when
                    not c.relforcerowsecurity
                    and exists (select 1 from reach as x where x.role_oid = r.oid and x.via_oid = c.relowner)
                    then 'owner'
                when exists (
                    select 1 from reach as x
                    inner join pg_catalog.pg_roles as v on x.via_oid = v.oid
                    where x.role_oid = r.oid and (v.rolbypassrls or v.rolsuper)
                ) then 'bypass'
            end as why
    ) as w
    where
        c.relkind in ('r', 'p') and n.nspname !~ '^pg_' and n.nspname <> 'information_schema' and w.why is not null
        and (
            exists (
                select 1 from reach as x
                cross join lateral pg_catalog.aclexplode(
                    coalesce(c.relacl, pg_catalog.acldefault('r'::"char", c.relowner))
                ) as e (grantor, grantee, privilege_type, is_grantable)
                where x.role_oid = r.oid and e.grantee in (0, x.via_oid)
            )
            or exists (
                select 1 from reach as x
                inner join pg_catalog.pg_attribute as a on c.oid = a.attrelid and a.attnum > 0 and not a.attisdropped
                cross join lateral pg_catalog.aclexplode(a.attacl) as e (grantor, grantee, privilege_type, is_grantable)
                where x.role_oid = r.oid and e.grantee in (0, x.via_oid)
            )
        )
    union all
    select 'not_checked rls_off no client role named in sql/roles.txt'
    where not exists (select 1 from named where kind = 'client')
    union all
    select 'not_checked rls_off role ' || pg_catalog.quote_ident(named.name) || ' does not exist'
    from named
    where not exists (select 1 from pg_catalog.pg_roles as r where r.rolname = named.name)
)

select line collate "C" as line
from findings
order by line;
