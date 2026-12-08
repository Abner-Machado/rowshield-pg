# RLS review checklist

Use this file before opening the pull request and again in review.
Any item answered "no" is work to do, not a note to explain away.

## Schema and roles

- [ ] Every table with tenant or user data has RLS enabled
- [ ] Every RLS table also has FORCE ROW LEVEL SECURITY
- [ ] Application role does not own tables and lacks BYPASSRLS
- [ ] Migration role is separate from the application role
- [ ] Grants to the application role are per verb, never blanket

## Tenant context

- [ ] Context is set per transaction with set_config true or SET LOCAL
- [ ] No session wide tenant setting survives on pooled connections
- [ ] Policies read tenant through one stable helper function
- [ ] Missing context fails closed to zero rows

## Policies

- [ ] One policy per verb, no FOR ALL shortcut
- [ ] UPDATE policies pair USING with WITH CHECK
- [ ] INSERT policies carry WITH CHECK on the tenant predicate
- [ ] Predicates are simple column comparisons
- [ ] SECURITY DEFINER helpers have fixed search_path
- [ ] PUBLIC execute is revoked on helper functions
- [ ] COMMENT ON POLICY states the protected asset and denied path

## Data model and performance

- [ ] Every tenant-owned table, children included, has tenant_id
- [ ] Every policy column is indexed, tenant first in composites
- [ ] Views use security_invoker on Postgres 15 and later
- [ ] Hot queries were EXPLAINed as the application role

## Tests and tooling

- [ ] SQL tests run with SET ROLE as the real application role
- [ ] Cross-tenant read attempt returns zero rows
- [ ] Cross-tenant update attempt changes zero rows
- [ ] Cross-tenant insert attempt fails with policy error
- [ ] Support access uses a narrow audited role, never bypass
- [ ] Policies ship in versioned migrations, never by hand

## Supabase only

- [ ] Policies compare against auth.uid() for user data
- [ ] Tenant scope comes from JWT claims, not client headers
- [ ] service_role key exists only on server side code
