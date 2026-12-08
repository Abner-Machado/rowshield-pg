-- 0002: tenant tables with deny by default RLS and one policy per verb.

CREATE TABLE public.orders (
    id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id  uuid NOT NULL,
    user_id    uuid NOT NULL,
    status     text NOT NULL DEFAULT 'pending',
    total_cents bigint NOT NULL DEFAULT 0,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (tenant_id, id)
);

CREATE TABLE public.order_items (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id       uuid NOT NULL,
    order_id        uuid NOT NULL,
    sku             text NOT NULL,
    quantity        integer NOT NULL CHECK (quantity >= 1),
    unit_price_cents bigint NOT NULL CHECK (unit_price_cents >= 0),
    FOREIGN KEY (tenant_id, order_id)
        REFERENCES public.orders (tenant_id, id)
);

ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders FORCE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items FORCE ROW LEVEL SECURITY;

CREATE INDEX orders_tenant_created_idx
    ON public.orders (tenant_id, created_at DESC, id);
CREATE INDEX order_items_tenant_order_idx
    ON public.order_items (tenant_id, order_id);

REVOKE ALL ON public.orders, public.order_items FROM PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE
    ON public.orders, public.order_items TO app_user;

CREATE POLICY orders_select_tenant ON public.orders
    FOR SELECT
    USING (tenant_id = app.current_tenant_id());
COMMENT ON POLICY orders_select_tenant ON public.orders IS
    'Reads stay inside the tenant of the current transaction.';

CREATE POLICY orders_create_tenant ON public.orders
    FOR INSERT
    WITH CHECK (tenant_id = app.current_tenant_id());
COMMENT ON POLICY orders_create_tenant ON public.orders IS
    'New rows must belong to the tenant of the current transaction.';

CREATE POLICY orders_update_tenant ON public.orders
    FOR UPDATE
    USING (tenant_id = app.current_tenant_id())
    WITH CHECK (tenant_id = app.current_tenant_id());
COMMENT ON POLICY orders_update_tenant ON public.orders IS
    'Updates see own rows and must write back own rows only.';

CREATE POLICY orders_delete_tenant ON public.orders
    FOR DELETE
    USING (tenant_id = app.current_tenant_id());
COMMENT ON POLICY orders_delete_tenant ON public.orders IS
    'Deletes stay inside the tenant of the current transaction.';

CREATE POLICY order_items_select_tenant ON public.order_items
    FOR SELECT
    USING (tenant_id = app.current_tenant_id());
COMMENT ON POLICY order_items_select_tenant ON public.order_items IS
    'Item reads stay inside the tenant stamped on the item row.';

CREATE POLICY order_items_create_tenant ON public.order_items
    FOR INSERT
    WITH CHECK (tenant_id = app.current_tenant_id());
COMMENT ON POLICY order_items_create_tenant ON public.order_items IS
    'New items must carry the tenant of the current transaction.';

CREATE POLICY order_items_update_tenant ON public.order_items
    FOR UPDATE
    USING (tenant_id = app.current_tenant_id())
    WITH CHECK (tenant_id = app.current_tenant_id());
COMMENT ON POLICY order_items_update_tenant ON public.order_items IS
    'Item updates see own rows and write back own rows only.';

CREATE POLICY order_items_delete_tenant ON public.order_items
    FOR DELETE
    USING (tenant_id = app.current_tenant_id());
COMMENT ON POLICY order_items_delete_tenant ON public.order_items IS
    'Item deletes stay inside the tenant of the current transaction.';
