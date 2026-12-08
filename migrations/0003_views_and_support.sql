-- 0003: invoker view plus a narrow support read path.
-- Support access is granted per ticket through app.support_tenant_id,
-- set per transaction by the tooling, never as session state.

CREATE VIEW public.order_totals
    WITH (security_invoker = true) AS
SELECT tenant_id, order_id,
       SUM(quantity * unit_price_cents) AS total_cents
FROM public.order_items
GROUP BY tenant_id, order_id;

GRANT SELECT ON public.order_totals TO app_user;
GRANT SELECT ON public.orders, public.order_items TO support_reader;

CREATE POLICY orders_support_select ON public.orders
    FOR SELECT TO support_reader
    USING (
        tenant_id =
            NULLIF(current_setting('app.support_tenant_id', true), '')::uuid
    );
COMMENT ON POLICY orders_support_select ON public.orders IS
    'Support reads one tenant per ticket, set per transaction.';

CREATE POLICY order_items_support_select ON public.order_items
    FOR SELECT TO support_reader
    USING (
        tenant_id =
            NULLIF(current_setting('app.support_tenant_id', true), '')::uuid
    );
COMMENT ON POLICY order_items_support_select ON public.order_items IS
    'Support item reads follow the same one tenant per ticket rule.';
