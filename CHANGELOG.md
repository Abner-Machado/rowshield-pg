# Changelog

All notable changes to RowShield PG are recorded in this file.
The format follows Keep a Changelog.
Versions follow Semantic Versioning.

## [1.0.0] - 2026-12-07

### Added

- 22 Row Level Security principles with practice and common mistake
  for each principle, in `row-level-security-principles.md`.
- Versioned SQL migrations for tenant context helpers and for a
  tenant scoped orders schema with one policy per verb.
- Invoker view and narrow support read policies in migration 0003.
- Cross-tenant SQL test script covering read, update, insert and
  delete attempts across tenants.
- Review checklist for schema changes and policy changes.
- Release notes for v1.0.0 in `releases/v1.0.0.md`.

### Notes

- SQL in `migrations/` targets PostgreSQL 15 or later.
- Roles `app_user` and `support_reader` must exist before the
  migrations run. Role creation stays with environment setup.
- Released under the MIT License.
