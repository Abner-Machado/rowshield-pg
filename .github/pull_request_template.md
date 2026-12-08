## What changes

Describe the effect on data access in one or two sentences. Name
the tables, roles and verbs touched by this change.

## Type of change

- [ ] New table with RLS
- [ ] New or changed policy
- [ ] New or changed role or grant
- [ ] View or helper function change
- [ ] Test only
- [ ] Documentation

## RLS checklist

- [ ] I ran `rls-review-checklist.md` item by item
- [ ] Policies ship in a versioned migration
- [ ] Deny by default still holds for every verb touched
- [ ] Cross-tenant test covers the path changed here
- [ ] No bypass and no owner connection in application paths

## Risk and rollback

State what leaks or breaks if this change is wrong, and how to roll
back: migration down script, policy drop, or deploy of the previous
release, as fits the change.
