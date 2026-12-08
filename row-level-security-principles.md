# Postgres Row Level Security principles

This file expands the 22 principles from the
[README.md](README.md), one by one. Each principle states the rule,
why it matters, the practice to follow, and the mistake that shows
up in review.

Confidence is the rating declared in the source list, from 0 to 1.

## 1. Enable RLS on every tenant or user table

Confidence declared: 0.95

If a table holds tenant or user data, RLS is part of the table
definition, not an optional hardening step for later. The review
rule is blunt: a tenant-data table without RLS in the same schema
counts as a bug, no matter how careful the application queries look.

### In practice

- Run `ALTER TABLE ... ENABLE ROW LEVEL SECURITY` in the same
  migration that creates the table.
- Audit new schemas with a query that lists tables lacking RLS.
- Treat advisory writes through a superuser connection as a
  finding, not a workflow.

### Common mistake

Enable RLS on the main table and forget the side table that stores
addresses, attachments metadata, or audit rows for the same tenant.

## 2. Use FORCE ROW LEVEL SECURITY

Confidence declared: 0.85

Without `FORCE`, the table owner bypasses policies. Owners create
tables, run migrations, and sometimes serve debugging queries. If
the owner bypasses the fence, the most powerful connection in the
stack is also the least controlled one.

### In practice

- Run `ALTER TABLE ... FORCE ROW LEVEL SECURITY` next to `ENABLE`.
- Keep the migration role separate from the application role.
- Test reads as the owner role and as the application role.

### Common mistake

Enable RLS, feel done, and keep using an owner connection in the
application. Every policy in the schema is decoration for that
connection.

## 3. Start from deny by default

Confidence declared: 0.95

With RLS enabled and no policy, the answer is zero rows. That
default is the safest starting point in the database: access exists
only where a named policy grants it, verb by verb.

### In practice

- Create policies one verb at a time as access is approved.
- Name each policy with table and verb, for example
  `orders_select_tenant`.
- Review new tables with RLS on and no policy as valid state.

### Common mistake

Create one wide policy up front "temporarily" and tighten it
later. Later rarely comes, and the wide policy becomes the real
access model by accident.

## 4. The app role never owns tables, never bypasses RLS

Confidence declared: 1.00

The connection role used by the application must not own the
tables and must not hold `BYPASSRLS`. Ownership in PostgreSQL
carries policy bypass. A bypass attribute turns every policy into
a suggestion for that role.

### In practice

- Create tables as a dedicated migration role.
- Connect the application as a low privilege role with grants only.
- Grant table access verb by verb to the application role.
- Audit role attributes in CI or in a scheduled check.

### Common mistake

Ship the app with the same credentials used for migrations. One
leaked connection string then holds DDL rights and RLS bypass in
the same hand.

## 5. Tenant context per transaction, never per pooled session

Confidence declared: 0.95

Poolers reuse connections across requests and users. A session
wide setting survives the request that set it and can leak into
the next tenant served by the same pooled connection. Transaction
local settings die with the transaction, which is the lifetime you
actually want.

### In practice

- Set context at the start of the transaction with
  `SELECT set_config('app.tenant_id', $1, true)` or `SET LOCAL`.
- Pass the authenticated tenant from your auth layer, never from a
  client supplied header alone.
- Reset nothing by hand at commit time. `true` already scopes the
  setting to the transaction.

### Common mistake

Run `SET app.tenant_id` once after connecting through the pooler
and forget it. The next request on that connection reads as the
previous tenant.

## 6. One small helper function for tenant context

Confidence declared: 0.85

Policies that repeat raw `current_setting` calls get copied wrong
over time. A single stable SQL function gives every policy the same
reading, the same cast, and the same fail closed behavior when the
value is missing or empty.

### In practice

- Define `app.current_tenant_id()` as `LANGUAGE sql STABLE`.
- Return `NULL` on missing or empty setting with `NULLIF`.
- Use strict comparison to the helper in every predicate.
- Keep the function body free of table access.

### Common mistake

Let each policy parse the setting its own way. One policy treats
empty string as tenant zero, another fails with a cast error, and
the schema now has three different security models.

## 7. Separate policies per verb

Confidence declared: 0.80

`SELECT`, `INSERT`, `UPDATE` and `DELETE` are different decisions.
One `FOR ALL` policy hides which verbs were actually approved and
forces a single expression to serve reads and writes with opposite
risk profiles.

### In practice

- Create one policy per verb that the role is allowed to run.
- Give each policy a name that carries table and verb.
- Deny by omission: no policy for a verb means no rows for it.

### Common mistake

Approve read access for a role in review and discover a `FOR ALL`
policy also gave that role delete. The review looked at the verb
list and missed the only line that mattered.

## 8. Pair USING with WITH CHECK on writes

Confidence declared: 0.95

`USING` decides which existing rows a statement can see.
`WITH CHECK` decides which new rows a statement may produce.
`UPDATE` needs both, because the row before and the row after are
different security questions.

### In practice

- Put the same tenant predicate in `USING` and `WITH CHECK`.
- Apply the pair to `INSERT` and to `UPDATE` policies.
- Test writing a row with another tenant id and expect failure.

### Common mistake

Guard `UPDATE` with `USING` only. The statement finds only own
rows, then writes one back with a foreign tenant id, and the row
leaves the tenant that owned it without any error.

## 9. Simple predicates first, SECURITY DEFINER last

Confidence declared: 0.85

A policy like `tenant_id = app.current_tenant_id()` is cheap to
audit and cheap to index. Complexity belongs in application code or
in a reviewed helper function. `SECURITY DEFINER` changes who runs
the code and deserves the same scrutiny as a privilege grant.

### In practice

- Start every policy as a direct column comparison.
- Reach for a function only when the rule cannot stay simple.
- If a definer function is unavoidable, lock its search_path and
  revoke public execute, as principle 12 states.

### Common mistake

Build a mega function that joins four tables to decide visibility.
The policy becomes unreviewable, and the planner pays for it on
every row.

## 10. Index every column used in a policy predicate

Confidence declared: 0.90

RLS adds a predicate to every query. Without an index on the
predicate column, the planner scans the table to prove tenancy on
each row. The security layer becomes the performance incident.

### In practice

- Lead composite indexes with `tenant_id` for tenant tables.
- Add the sort or lookup column right after the tenant column.
- Check plans with `EXPLAIN` as the application role, not as owner.

### Common mistake

Index the business columns and leave `tenant_id` alone. Queries
stay fast until RLS lands, then every tenant query turns into a
scan wearing a security costume.

## 11. tenant_id on every tenant-owned table

Confidence declared: 0.85

Child tables inherit the tenant problem. Putting `tenant_id` on
the child row lets the policy compare one column on that row.
Joining up to the parent inside every policy is slower, easier to
break, and turns each child table into a parent query.

### In practice

- Add `tenant_id` to child tables at creation time, not later.
- Backfill from the parent once, then make the column `NOT NULL`.
- Add a foreign key from child tenant to the tenant table if the
  schema owns one.

### Common mistake

Leave `order_items` without `tenant_id` because orders has it. The
policy for items now depends on a join, and one missed join path
becomes the leak.

## 12. SECURITY DEFINER with fixed search_path, no PUBLIC execute

Confidence declared: 0.95

A `SECURITY DEFINER` function runs with the rights of its owner.
If `search_path` floats, an attacker who can create objects in an
earlier schema can steer name resolution and hijack the call.

### In practice

- Set `SET search_path = pg_catalog, public` in the function.
- Qualify table and function names inside the body.
- Run `REVOKE EXECUTE ... FROM PUBLIC` and grant by name.
- Prefer `SECURITY INVOKER` when the caller rights are enough.

### Common mistake

Ship a definer helper with default search_path and public execute
"for now". The helper becomes the quietest privilege escalation in
the schema, reviewed by nobody because it looks like plumbing.

## 13. Views run as owner unless security_invoker is set

Confidence declared: 0.90

By default a view checks permissions as its owner. RLS on the base
tables therefore does not protect data read through the view in the
way the author expects. PostgreSQL 15 added `security_invoker` to
run the view with the caller rights instead.

### In practice

- Create views with `WITH (security_invoker = true)` on PG 15+.
- Test the view as the application role, not only as owner.
- Document any view that intentionally runs as owner.

### Common mistake

Wrap a protected table in a friendly view for the API and discover
in production that the view happily serves every tenant, because
the owner has no policy limits in that path.

## 14. Supabase policies from auth.uid() and JWT claims

Confidence declared: 0.95

On Supabase, identity arrives from Auth. Policies read
`auth.uid()` for the user and claims from `auth.jwt()` for tenant
scope. The client-facing key is publishable by design. The
`service_role` key bypasses RLS entirely and belongs on a server
only, never in a browser or mobile bundle.

### In practice

- Compare `user_id` to `auth.uid()` in user-owned policies.
- Read tenant claims from the JWT instead of trusting a header.
- Keep `service_role` on the server, out of client artifacts.
- Test with real user tokens, not only with the dashboard SQL tab.

### Common mistake

Ship `service_role` in the mobile app "temporarily" to skip a
policy bug. Every table becomes readable by anyone with the app
binary, and RLS stops existing for that project.

## 15. Test policies with SET ROLE and session context

Confidence declared: 0.90

Policy review on paper misses role and context mistakes. SQL tests
that switch to the real role with `SET ROLE`, set the tenant
context, and assert visible rows catch what reading cannot.

### In practice

- Seed two tenants with overlapping identifiers where useful.
- Assert reads, inserts, updates and deletes per role per tenant.
- Run the test as the application role, owner, and support role.
- Keep assertions in SQL migrations checks or a dedicated suite.

### Common mistake

Test policies connected as the table owner with `FORCE` off in a
dev database. Everything passes, and production, where force and
roles differ, behaves like a different schema.

## 16. Cross-tenant attack test in CI

Confidence declared: 0.95

A test that asks for tenant B data while acting as tenant A is the
test this whole design exists for. It belongs in CI, seeded, boring
and green on every run, so a policy change that opens a leak fails
before deploy.

### In practice

- Attempt read of another tenant row and expect zero rows.
- Attempt update of another tenant row and expect zero rows
  changed or a policy error, by design choice documented in test.
- Attempt insert with a foreign tenant id and expect rejection.
- Fail the build when any attempt returns or mutates a row.

### Common mistake

Cover the happy path in CI and leave cross-tenant attempts to
manual review. The first real attempt then happens in production,
with real rows.

## 17. EXPLAIN hot queries as the application role

Confidence declared: 0.80

Policies append predicates to your SQL. A plan captured as owner
can hide a scan that appears the moment RLS predicates land. The
plan that matters is the one under the role that runs the query.

### In practice

- Set role and tenant context, then run `EXPLAIN` on hot paths.
- Confirm the tenant leading index serves the predicate.
- Re-check plans after policy changes, not only after index work.

### Common mistake

Ship a correct policy with a sequential scan on a hot table.
Security passes review, latency pages the team, and someone
proposes disabling RLS to fix a plan problem.

## 18. Policies live in versioned migrations

Confidence declared: 0.90

A policy created by hand in a console exists in one environment
and in nobody's notes. Versioned migrations keep policy, table and
grants in the same reviewable change, with the same rollback story
as the rest of the schema.

### In practice

- Ship policy DDL in the migration that ships the table change.
- Name migrations in order and never edit one already applied.
- Recreate a fresh database from migrations in CI.

### Common mistake

Fix a policy in the production console during an incident and
forget to port it back. The next environment rebuild reopens the
hole the incident just closed.

## 19. RLS is defense in depth, the app still scopes queries

Confidence declared: 0.75

RLS is the last fence, not the only one. Application queries still
filter by tenant. That belt and suspenders shape means a missed
filter in code meets a policy in the database, instead of meeting
production data.

### In practice

- Keep tenant predicates in application queries.
- Let RLS catch what code review and tests miss.
- Log policy denials as signals, not as noise to silence.

### Common mistake

Remove tenant filters from queries because "RLS handles it", then
debate with a performance problem where the planner cannot use the
application filter that used to shape the plan.

## 20. Avoid recursive policies and slow nested subqueries

Confidence declared: 0.80

A policy that queries a table protected by a policy that queries
the first table again can recurse until the statement dies. Even
without a cycle, nested subqueries inside predicates multiply cost
per row.

### In practice

- Prefer denormalized `tenant_id` over parent joins in policies.
- Watch for policies on helper tables used inside other policies.
- Test with data volumes that resemble production, not with three
  rows in a dev database.

### Common mistake

Write a policy that reads a membership table, while the membership
table policy reads the main table for context. The first real
query returns `infinite recursion detected in policy`.

## 21. Support tooling gets a narrow audited role

Confidence declared: 0.85

Support needs access. Bypass gives no access control at all. It
only removes the fence and calls the result convenience. A dedicated role with scoped policies can read the
tenant a ticket names, write nothing it should not, and leave an
audit trail tied to a person.

### In practice

- Create a support role with policies bound to an explicit context
  setting such as `app.support_tenant_id`.
- Grant `SELECT` only where the job needs it.
- Log who assumed the role and for which tenant, outside the rows.

### Common mistake

Give the support tool the owner connection "because tickets are
urgent". The audit story becomes one shared login and every
investigation starts with a shrug.

## 22. Document each policy with COMMENT ON POLICY

Confidence declared: 0.65

A policy name says which verb it allows. A comment says why the
rule exists, which tenant shape it protects, and what would break
if someone widened it. That sentence is what survives the next
refactor and the next new hire.

### In practice

- Add `COMMENT ON POLICY` in the same migration as the policy.
- State the protected asset and the denied path in one line.
- Update the comment in the same PR that changes the predicate.

### Common mistake

Leave policies uncommented because the predicate "is obvious".
Two refactors later, nobody can tell a deliberate narrow rule from
an accidental one, and the wide change wins by default.

## Closing rule

Read the schema as an attacker with a valid login for one tenant.
Every table, view and helper should answer the same question with
the same boring result: you see your rows, you write your rows,
and nothing else exists for your connection.
