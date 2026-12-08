# RowShield PG

![RowShield PG](docs/banner.png)

PostgreSQL Row Level Security for multi-tenant apps, written the way
a backend engineer writes it after shipping tenant isolation in
production and sleeping well afterwards.

RowShield PG is a field guide plus ready-to-adapt SQL: 22 principles,
versioned migrations, a cross-tenant test script, and a review
checklist. The goal is simple to state and hard to improvise under
pressure: tenant A never reads, writes, or guesses the existence of
tenant B rows through the application connection.

## The rule underneath everything

The database decides who sees which row. The application sends
identity per transaction. Policies deny by default. Every exception
is a named policy, a named role, and a test that proves the fence
holds.

A table that stores tenant or user data and has no RLS enabled is a
bug in this codebase, not a style choice.

## Start here

1. Read the first six principles in
   [row-level-security-principles.md](row-level-security-principles.md).
   They fix the threat model: roles, deny by default, and per
   transaction context.
2. Copy the shape of `migrations/` into your migration tool of
   choice. The SQL here is plain PostgreSQL 15 or later.
3. Run `tests/cross_tenant_test.sql` against a seeded database and
   make it part of CI before the feature ships.
4. Review every future policy change with
   [rls-review-checklist.md](rls-review-checklist.md).

## Repository structure

```text
.
|-- README.md
|-- row-level-security-principles.md
|-- rls-review-checklist.md
|-- CHANGELOG.md
|-- releases/
|   `-- v1.0.0.md
|-- migrations/
|   |-- 0001_app_context.sql
|   |-- 0002_orders_rls.sql
|   `-- 0003_views_and_support.sql
|-- tests/
|   `-- cross_tenant_test.sql
`-- .github/
    |-- pull_request_template.md
    `-- release.yml
```

## The 22 principles at a glance

Confidence is the rating declared in the source list, from 0 to 1.
High numbers go first because they prevent the incidents you do not
want to explain twice.

| No. | Principle | Confidence |
| ----- | ----------- | ------------ |
| 1 | RLS on every tenant or user table, no exceptions | 0.95 |
| 2 | FORCE ROW LEVEL SECURITY on every RLS table | 0.85 |
| 3 | Deny by default, allow by explicit policy | 0.95 |
| 4 | App role never owns tables, never has BYPASSRLS | 1.00 |
| 5 | Tenant context per transaction, never pooled session | 0.95 |
| 6 | One stable helper function for tenant context | 0.85 |
| 7 | One policy per verb, no FOR ALL shortcut | 0.80 |
| 8 | Pair USING with WITH CHECK on writes | 0.95 |
| 9 | Simple predicates, SECURITY DEFINER only when needed | 0.85 |
| 10 | Index every policy column, tenant first | 0.90 |
| 11 | tenant_id on every tenant-owned table | 0.85 |
| 12 | Fixed search_path and no PUBLIC execute on helpers | 0.95 |
| 13 | Views with security_invoker on Postgres 15 and later | 0.90 |
| 14 | Supabase policies from auth.uid() and JWT claims | 0.95 |
| 15 | Test with SET ROLE against the real app role | 0.90 |
| 16 | Cross-tenant attack test in CI | 0.95 |
| 17 | EXPLAIN hot queries as the application role | 0.80 |
| 18 | Policies live in versioned migrations | 0.90 |
| 19 | RLS is defense in depth, the app still scopes queries | 0.75 |
| 20 | Watch for recursive policies and slow subqueries | 0.80 |
| 21 | Support tooling gets a narrow audited role | 0.85 |
| 22 | COMMENT ON POLICY explains intent | 0.65 |

Full text, principle by principle, in
[row-level-security-principles.md](row-level-security-principles.md).

## Keywords this repository answers

Postgres Row Level Security setup, multi-tenant RLS policies,
`FORCE ROW LEVEL SECURITY`, `set_config` per transaction, policy
test with `SET ROLE`, Supabase RLS with `auth.uid()`, tenant
isolation in PostgreSQL, cross-tenant access test in CI.

## Status and release

Current release: [v1.0.0](releases/v1.0.0.md). History and upgrade
notes live in [CHANGELOG.md](CHANGELOG.md).

Author: Abner Machado, <https://github.com/Abner-Machado>

Released under the [MIT License](LICENSE). This content was
prepared to paste straight into GitHub with no build step.
