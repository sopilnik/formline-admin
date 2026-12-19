# 0001 Check the code style with ESLint, without Prettier

Status: accepted

## Context
The panel has never used Prettier: `package.json` does not list it and no Prettier configuration is tracked. The style
lives in `eslint.config.mjs`. The authored code uses single quotes and no semicolons, which the `quotes` and `semi`
rules set. `@stylistic/eslint-plugin` sets the blank lines between statements, forbids padded blocks and runs of empty
lines, and `curly` puts braces on every body. `pnpm lint`, which CI runs, fails on any warning. The shadcn primitives in
`src/components/ui/` keep the generator's own style and stay out of these rules. `.editorconfig` gives editors the
indent, the line endings and the final newline.

## Decision
The style check is ESLint with `--max-warnings 0`. `prettier --check .` is not run.

## Alternatives
Prettier's defaults are double quotes and semicolons, so adding it means configuring it to match the rules above and
deciding which of the two tools owns each of them, in a change that also reformats whatever Prettier lays out
differently.

## Consequences
Nothing checks indentation, line width or the spacing inside a line; they rest on `.editorconfig` and on reading the
diff. A later change that adds a formatter settles the rules it shares with ESLint and puts the format check back.
