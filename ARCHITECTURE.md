# Architecture

## Where a new piece goes
- A new page: a folder under `app/(app)/` for a signed-in member, whose layout calls `requireSession`, or under
  `app/(auth)/` for the pages before sign-in. It reads its data through a function of `src/server/dal/` inside
  `withWorkspace`, and its components go into a feature folder of `src/components/`.
- A new change a member can make: a Server Action in `src/server/actions/`. It reads the session with `requireSession`,
  checks `can(role, '<action>', kind)` from `src/server/authz/matrix.ts`, parses its form with zod, and writes through
  `src/server/dal/` or the feature folder of `src/server/` that owns the rule.
- A new permission: an entry in the `Action` type and in `MATRIX` of `src/server/authz/matrix.ts`. `MATRIX` is a
  `Record<Action, …>`, so the type checker names the entry a new action lacks.
- A new table that belongs to a workspace: a `workspace_id` column, `enable row level security`, one policy per
  operation for the database role `app`, with the member roles in its condition, and its grants, all in the migration
  that creates it; its table definition in `src/server/db/schema/`; and its name in `everyTable` of
  `tests/int/rls.test.ts`, which fails for any table the `app` role can read that the test does not name.
- A new table that belongs to no workspace goes into `globalTables` of the same test, and its grants are the narrowest
  the code needs.
- A new migration: the next number in `src/server/db/migrations/`. An applied file is never edited; a function that
  changes is redefined with `create or replace function` in the new file, or dropped first and created again when its
  signature changes.
- A new message: the same key in `messages/en.json` and `messages/ru.json` (`tests/unit/messages.test.ts` compares
  them). A new locale starts in `src/i18n/locale.ts`.
- A new environment variable: `src/server/env.ts` for its shape and `src/server/config.ts` for the section that reads
  it.
- A new interface primitive: `pnpm exec shadcn add` into `src/components/ui/`, adapted as `src/components/ui/README.md`
  says; the style rules of `eslint.config.mjs` leave that folder out.

## Shape
A Next.js App Router application that runs as one container behind bunny's edge, with PostgreSQL 18 behind a
transaction-mode pooler. `proxy.ts` refuses a request that did not come through the edge (the exceptions are under
Security), sets the per-request Content Security Policy nonce and serves a maintenance page while the database is
unreachable. Pages and Server Actions in `app/` and `src/server/actions/` call the data access layer in
`src/server/dal/`, which only ever runs inside `withWorkspace`: one transaction that sets the workspace, the user and
the role for row-level security. Work that comes before a workspace is set, or spans several, goes through definer
functions in the database instead; only the order ingest enters two workspaces in one transaction. Three kinds of
workspace share the schema: a `template` that holds the generated demo data, the `owner` workspace that receives the
store's Stripe test orders, and a `sandbox` copy of the template for each visitor. The container's start
(`scripts/start.ts`) migrates the database as the schema owner's member, checks that the application role is not
over-privileged and then starts the server with the application role alone. A daily job in the server process
(`src/server/jobs/daily.ts`) deletes expired sandboxes, purges old rows, deletes queued images from storage and
pseudonymises old store customers.

## Module graph
<!-- generated: depcruise --no-config --ts-config tsconfig.json --include-only '^(app|scripts|src|db)/' --exclude '\.test\.' --collapse '^(app|scripts|db|src/[^/]+)/' --output-type text app scripts src db -->
```text
app/ → src/components/
app/ → src/lib/
app/ → src/server/
scripts/ → src/server/
scripts/ → db/
scripts/ → src/lib/
src/components/ → src/lib/
src/components/ → src/server/
src/components/ → src/i18n/
src/lib/ → src/i18n/
src/lib/ → db/
src/server/ → src/lib/
src/server/ → src/i18n/
src/server/ → db/
```

## Invariants
- The server reaches workspace data only through `withWorkspace` (or `withWorkspaces` in the order ingest) or, where no
  workspace is set yet or the work spans several, through a definer function. The settings `withWorkspace` makes are
  transaction-local, so a pooled connection carries no identity from one request to the next, and outside it the row
  policies show the `app` role no workspace row (`tests/int/rls.test.ts`).
- Every policy reads `fa.app_workspace()`, which returns null when nothing is set, and a null matches no row; the
  policies that also depend on the member read `fa.app_role()` or `fa.app_user()`.
- The permission matrix decides what the interface offers and what a Server Action accepts. It does not gate the
  actions before sign-in, sign-out, re-authentication, the demo's reset and user switch, notifications, accepting an
  invitation or the theme and language menus. The database enforces the role limits again on a member's writes to the
  store and the team and on reads of the activity log, the outbox and the invitations, with the policies and a trigger
  on `fa.users`.
- Row-level security is enabled and not forced on the workspace tables: `schema_owner`, which owns them and which the
  definer functions run as, is exempt, and the `app` role never is. The server refuses to run as a role that bypasses
  row-level security, can create roles or databases, owns relations in `fa`, or belongs to another role
  (`src/server/db/role-check.ts`, run by the container start and again when the server starts).
- Every definer function sets `search_path = pg_catalog, pg_temp`.
- A statement of the `app` role is bounded by a 30 s statement timeout and a 10 s lock timeout set on the role by the
  migration runner.
- A stored file is addressed only by a path matching `MEDIA_PATH` (`src/server/media/storage.ts`); both storage
  implementations check it before every read, write and delete.
- In the container a key or token named in `SECRET_SETTINGS` (`src/server/env.ts`) is refused when it carries one of the
  placeholders this repository publishes, and a database address is refused when its password is one this repository
  publishes.
- The template's generated data follows deterministically from `TEMPLATE_VERSION` (`db/seed/`); its timestamps are
  relative to `TEMPLATE_EPOCH` and shifted when a sandbox is created.

## Security
- Trust boundaries:
  - the edge: `proxy.ts` accepts a request only with the shared secret in `x-origin-auth` (compared in constant time)
    and a valid address in `x-client-ip`, except the liveness probe, the static build files, the images under
    `posters/` and `favicon.ico`;
  - Server Actions and route handlers: each parses its input, with zod or with its own parser, and, apart from the
    public entry points below, reads the session first;
  - the Stripe webhook: a delivery proves itself with Stripe's signature over the raw body, at most 64 KB, before
    anything is parsed;
  - uploads: `POST /api/media` takes a JPEG, PNG or WebP of at most 2 MB and 40 megapixels and re-encodes it;
  - the database: the `app` role through the pooler, never the migrator's address;
  - the environment: validated by `src/server/env.ts` when the server starts; `proxy.ts`, the pool, the logger and the
    health route also read variables directly.
- Roles and access:
  - a member has one role in one workspace: `owner`, `admin`, `manager` or `viewer`; the order ingest, the daily job,
    sign-in and the owner lookup of setup and recovery run as `system`. `src/server/authz/matrix.ts` says which role may
    do which action in which kind of workspace;
  - database roles: `schema_owner` owns the schema and cannot log in; the migrator logs in as its member and runs only
    at container start, for `pnpm db:migrate` and for `pnpm owner:recovery`; `app` logs in through the pooler, owns
    nothing and has only the grants of the migration runner (connect on the database, usage on the schema `fa`) and of
    `0004_rls.sql` and later migrations. The access matrix of the database is generated from the catalog into
    `sql/catalog-baseline.txt`, one `matrix` line per role, object and privilege;
  - four tables have no row-level rules and are open to `app`: `rate_limits`, `stripe_events`, `used_challenges` and
    `pending_media_deletions`. They belong to no workspace, so they have no `workspace_id` for a policy to compare, and
    `tests/int/rls.test.ts` names them as the global tables. Their grants are narrow: `rate_limits` select, insert and
    update; `stripe_events` and `used_challenges` select and insert; `pending_media_deletions` select, insert and
    delete. Their keys are a purpose, a window start and a subject in `rate_limits`, a Stripe event id, a hashed passkey
    challenge and a storage path; no endpoint reads them back to a visitor. A subject is a keyed hash of an address or
    of an email, a session's token hash, or a workspace id with a user id.
- Public entry points, with their limits: `/sign-in` and its second-factor step, `/setup` (only until the owner exists,
  and with the setup token), `/recover` (with a one-time code), the demo entry that opens a sandbox (five an hour per
  address, at most 100 live), the theme and language menus (they set a cookie, and a signed-in member's profile too),
  `GET /api/auth/passkey-challenge`, `GET /api/health` (liveness without the edge headers, readiness with `?db=1`
  through the edge) and `POST /api/stripe/webhook` (signature). Counters in `fa.rate_limits`
  (`src/server/ratelimit/limits.ts`) cover failed sign-ins, second factors and passkeys, setup, recovery, CSV exports,
  uploads and the Stripe import; the demo entry counts inside its own function.
- Classes of data:
  - members (workspace users): email, name, an Argon2id password hash, an encrypted TOTP secret, hashed recovery codes,
    passkeys. They live as long as their workspace. A sandbox closes after 2 hours without activity, or 24 hours after
    creation at the latest, and the next demo entry or the daily job then deletes it with everything in it. It is
    deleted at once when its visitor signs out or resets the demo, and when the limit of live sandboxes is reached, the
    longest idle one, if idle for 15 minutes, is deleted to make room. The owner workspace has the one owner;
  - sessions: a hash of the token, the hash of the address, a summary of the user agent; the daily job purges expired
    sessions and failed sign-in entries older than 90 days;
  - store customers of the owner workspace: email, name, city and country, from Stripe's test checkout. The daily job
    replaces each customer's name, email and place with a pseudonym 30 days after the panel first saw them (an HMAC of
    the email, `PSEUDONYM_KEY`); orders and amounts stay. A pseudonymised copy of each order lives in the template,
    and new sandboxes show the latest 50 of these copies;
  - apart from those copies, the data a new sandbox starts with is generated and invented;
  - uploaded product images, in the bunny storage zone or a local folder. A file is queued for deletion when no product
    uses its image any more or its sandbox is deleted, and the daily job deletes it from storage, trying a failed
    deletion again on a later run. The files of an upload whose save failed are removed at once, or queued if storage
    refuses that;
  - logs: the server's logger writes structured lines, with credentials, cookies, one-time codes and the values of a
    failed query redacted (`src/server/log.ts`); a client address is stored only as a keyed hash (`IP_HASH_KEY`).
  - Not documented here, because no code or setting records it: the retention of backups and of the platform's own logs.
- Secrets, by name:
  - `DATABASE_URL` and `DATABASE_URL_MIGRATOR`, the two database connections;
  - `ORIGIN_AUTH_SECRET`, `IP_HASH_KEY`, `COOKIE_SIGNING_KEY` and `TOTP_ENCRYPTION_KEYS`: the edge secret, the key of
    the address and email hashes, the key that signs the passkey challenge cookie and the keys that encrypt the TOTP
    secrets; `OWNER_SETUP_TOKEN` until the owner exists;
  - `BUNNY_STORAGE_KEY`, the media zone;
  - `STRIPE_WEBHOOK_SECRET`, `STRIPE_RESTRICTED_KEY` and `PSEUDONYM_KEY`, the store ingest;
  - `BUNNY_API_KEY`, the account key of the `production` environment in GitHub Actions, used by the deploy, the probes
    and the budget guard. The workflows' token is read-only except in two jobs of the deploy workflow: the image job
    writes to the registry, and the deploy job has write access to Actions, to switch the budget guard on again.
