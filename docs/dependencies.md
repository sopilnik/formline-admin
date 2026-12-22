# Dependencies

Runtime packages end up in the server's standalone build or in the browser bundle. Development packages build, lint,
type-check and test the panel. Versions are exact in `package.json` and resolved in `pnpm-lock.yaml`. Each line carries
the date of its last check.

## Runtime

| Name | Version | Purpose | Why this one | Alternative that lost | Checked |
| --- | --- | --- | --- | --- | --- |
| @base-ui/react | 1.10.0 | The unstyled, accessible primitives of the interface, used in `src/components/ui/` and `src/components/app/` | shadcn's `base-nova` style, set in `components.json`, is built on it | sonner for the toast: it injects a `<style>` element that the Content Security Policy blocks | 2026-12-22 |
| @node-rs/argon2 | 2.2.2 | Hashes and verifies passwords with Argon2id (`src/server/auth/passwords.ts`); native code | not recorded | not recorded | 2026-12-17 |
| @simplewebauthn/browser | 14.2.0 | Starts the passkey registration and sign-in ceremonies in the browser (`src/lib/passkeys.ts`) | the client half of `@simplewebauthn/server` | not recorded | 2026-12-19 |
| @simplewebauthn/server | 14.2.1 | Creates passkey options and verifies registration and authentication responses (`src/server/auth/passkeys.ts`) | not recorded | not recorded | 2026-12-22 |
| class-variance-authority | 0.7.1 | Variant classes of the `button` and `toggle` primitives | the shadcn primitives are written with it | not recorded | 2026-12-17 |
| clsx | 2.1.1 | Joins class names in `cn` (`src/lib/utils.ts`) | one of the two packages `cn` is written with, the helper the shadcn primitives use | the `cn` package the shadcn CLI imports by default | 2026-12-17 |
| drizzle-orm | 0.45.4 | Typed queries and the table definitions in `src/server/db/schema/`, run inside `withWorkspace` | not recorded | not recorded | 2026-12-17 |
| lucide-react | 1.94.0 | Icons | the icon library `components.json` names | not recorded | 2026-12-22 |
| next | 16.5.3 | App Router, Server Actions, route handlers, the edge proxy (`proxy.ts`) and the standalone build the image runs | not recorded | not recorded | 2026-12-22 |
| next-intl | 4.17.4 | Locale resolution and the English and Russian messages in `messages/` | not recorded | not recorded | 2026-12-22 |
| pg | 8.23.1 | The PostgreSQL driver: the application's pool, the migration runner and the container start; `esbuild` leaves it out of the start bundle | the driver drizzle's `node-postgres` adapter wraps | not recorded | 2026-12-17 |
| pino | 10.4.0 | Structured logs with the redaction of credentials and query values (`src/server/log.ts`) | not recorded | not recorded | 2026-12-17 |
| react | 19.3.1 | UI | Next.js requires it | none | 2026-12-17 |
| react-dom | 19.3.1 | Renders the pages | Next.js requires it | none | 2026-12-17 |
| server-only | 0.0.1 | Makes a client bundle that imports a server module fail the build; 77 server modules import it | the package Next.js documents for the purpose | not recorded | 2026-12-17 |
| sharp | 0.35.6 | Re-encodes uploaded product images to WebP and makes their small copies (`src/server/media/image.ts`); native code | not recorded | not recorded | 2026-12-17 |
| stripe | 23.4.0 | Verifies the webhook signature and reads Checkout Sessions with the restricted key (`src/server/stripe/`) | Stripe's own SDK | not recorded | 2026-12-22 |
| tailwind-merge | 3.7.3 | Resolves conflicting Tailwind classes in `cn` (`src/lib/utils.ts`) | one of the two packages `cn` is written with, the helper the shadcn primitives use | the `cn` package the shadcn CLI imports by default | 2026-12-17 |
| uqr | 0.1.3 | Draws the QR code of the authenticator setup page as SVG (`src/components/auth/qr-code.tsx`) | not recorded | not recorded | 2026-12-17 |
| zod | 4.6.7 | Schemas of the forms, the environment (`src/server/env.ts`), the workspace identity and the request bodies | not recorded | not recorded | 2026-12-17 |

## Development

| Name | Version | Purpose | Checked |
| --- | --- | --- | --- |
| @axe-core/playwright | 4.14.1 | Accessibility checks inside the end-to-end specs (`tests/e2e/a11y.ts`) | 2026-12-17 |
| @playwright/test | 1.66.1 | End-to-end specs in `tests/e2e`, run against the production build | 2026-12-22 |
| @stylistic/eslint-plugin | 6.1.0 | Blank-line and block-padding rules (decision 0001) | 2026-12-19 |
| @tailwindcss/postcss | 4.3.5 | Tailwind's PostCSS plugin (`postcss.config.mjs`) | 2026-12-17 |
| @types/node | 26.6.12 | Node types for the scripts and the tests | 2026-12-19 |
| @types/pg | 8.23.1 | Types of the `pg` driver | 2026-12-17 |
| @types/react | 19.3.4 | React types | 2026-12-22 |
| @types/react-dom | 19.3.0 | React DOM types | 2026-12-17 |
| esbuild | 0.28.2 | Bundles the container start into `dist/start.mjs` (`pnpm build:start`) | 2026-12-17 |
| eslint | 9.39.5 | Linter and style check | 2026-12-17 |
| eslint-config-next | 16.5.3 | Next.js and TypeScript rule sets | 2026-12-22 |
| shadcn | 4.24.1 | Adds and compares the components in `src/components/ui/`; its stylesheet is imported by `app/globals.css` | 2026-12-17 |
| tailwindcss | 4.3.5 | Styles | 2026-12-17 |
| tw-animate-css | 1.5.0 | Animation utilities the shadcn primitives use, imported by `app/globals.css` | 2026-12-22 |
| typescript | 6.0.3 | Type checker | 2026-12-17 |
| vitest | 5.1.2 | Unit and integration test runner | 2026-12-17 |
