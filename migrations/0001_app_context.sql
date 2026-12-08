-- 0001: tenant context helpers.
-- Roles app_user and support_reader must exist before this runs.
-- The migration role owns the schema objects created here.

CREATE SCHEMA IF NOT EXISTS app;

CREATE OR REPLACE FUNCTION app.current_tenant_id()
RETURNS uuid
LANGUAGE sql
STABLE
SET search_path = pg_catalog, public
AS $$
    SELECT NULLIF(current_setting('app.tenant_id', true), '')::uuid
$$;

COMMENT ON FUNCTION app.current_tenant_id() IS
    'Tenant of the current transaction. Missing value reads as NULL, so policies fail closed.';

CREATE OR REPLACE FUNCTION app.current_user_id()
RETURNS uuid
LANGUAGE sql
STABLE
SET search_path = pg_catalog, public
AS $$
    SELECT NULLIF(current_setting('app.user_id', true), '')::uuid
$$;

COMMENT ON FUNCTION app.current_user_id() IS
    'User of the current transaction. Missing value reads as NULL.';

REVOKE EXECUTE ON FUNCTION app.current_tenant_id() FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION app.current_user_id() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION app.current_tenant_id() TO app_user;
GRANT EXECUTE ON FUNCTION app.current_user_id() TO app_user;
