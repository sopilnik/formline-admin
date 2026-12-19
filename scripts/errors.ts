// How the scripts name an error in their one-line JSON logs: its own text, the innermost reason behind it, and for a
// Postgres error its SQLSTATE and the schema objects it names. A row's values stay out: the DETAIL, the hint and the
// context of an error can quote them, and so can the text of a data error (class 22).
import pg from 'pg'

const FIELDS = ['code', 'schema', 'table', 'column', 'dataType', 'constraint'] as const

type DatabaseFields = Partial<Record<(typeof FIELDS)[number], string>>

/**
 * An error's own text. Node tries every address of a host and, when all refuse, rejects with an AggregateError without a
 * message; its reasons are the errors it holds.
 */
export function messageOf(error: Error): string {
  if (error instanceof pg.DatabaseError && error.code?.startsWith('22')) {
    return 'Postgres data error, text left out'
  }
  if (!(error instanceof AggregateError) || error.message) {
    return error.message
  }

  return error.errors.map(e => (e instanceof Error ? e.message : String(e))).join('; ')
}

/** The innermost reason behind an error: "database unreachable after 5 attempts" may hide a refused password. */
function causeOf(error: unknown): string | undefined {
  let reason: string | undefined

  for (let e = error instanceof Error ? error.cause : undefined; e instanceof Error; e = e.cause) {
    reason = messageOf(e)
  }

  return reason
}

/** The fields of the Postgres error that is this error or the first of its causes. */
function databaseFieldsOf(error: unknown): DatabaseFields {
  for (let e: unknown = error; e instanceof Error; e = e.cause) {
    if (e instanceof pg.DatabaseError) {
      const found = e

      return Object.fromEntries(FIELDS.flatMap(field => (found[field] ? [[field, found[field]]] : [])))
    }
  }

  return {}
}

/** The fields of a failure line: `message`, then `cause` and the database's fields when the error has them. */
export function errorFields(error: unknown): { message: string; cause?: string } & DatabaseFields {
  const cause = causeOf(error)

  return {
    message: error instanceof Error ? messageOf(error) : String(error),
    ...(cause === undefined ? {} : { cause }),
    ...databaseFieldsOf(error),
  }
}
