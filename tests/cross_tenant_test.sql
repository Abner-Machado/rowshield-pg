-- Cross-tenant test script.
-- Run with: psql -v ON_ERROR_STOP=1 -f tests/cross_tenant_test.sql
-- Needs migrations 0001 to 0003 applied and roles app_user and
-- support_reader created. Everything runs in one transaction and
-- ends with ROLLBACK, so the seeds never reach the data set.

BEGIN;

-- Seed tenant A while acting with tenant A context.
SELECT set_config('app.tenant_id', '11111111-1111-1111-1111-111111111111', true);
INSERT INTO public.orders (id, tenant_id, user_id, status, total_cents)
VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        '11111111-1111-1111-1111-111111111111',
        'a1111111-1111-1111-1111-111111111111', 'pending', 100);
INSERT INTO public.order_items (id, tenant_id, order_id, sku, quantity, unit_price_cents)
VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaab',
        '11111111-1111-1111-1111-111111111111',
        'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'SKU-A', 1, 100);

-- Seed tenant B while acting with tenant B context.
SELECT set_config('app.tenant_id', '22222222-2222-2222-2222-222222222222', true);
INSERT INTO public.orders (id, tenant_id, user_id, status, total_cents)
VALUES ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        '22222222-2222-2222-2222-222222222222',
        'b2222222-2222-2222-2222-222222222222', 'pending', 200);
INSERT INTO public.order_items (id, tenant_id, order_id, sku, quantity, unit_price_cents)
VALUES ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbc',
        '22222222-2222-2222-2222-222222222222',
        'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'SKU-B', 2, 100);

-- Act as the real application role bound to tenant A.
SET LOCAL ROLE app_user;
SELECT set_config('app.tenant_id', '11111111-1111-1111-1111-111111111111', true);

DO $$
DECLARE
    n integer;
BEGIN
    SELECT count(*) INTO n FROM public.orders;
    IF n <> 1 THEN
        RAISE EXCEPTION 'cross tenant read leaked: % orders visible', n;
    END IF;
    SELECT count(*) INTO n FROM public.order_items;
    IF n <> 1 THEN
        RAISE EXCEPTION 'cross tenant read leaked: % items visible', n;
    END IF;
    SELECT count(*) INTO n FROM public.order_totals;
    IF n <> 1 THEN
        RAISE EXCEPTION 'cross tenant view leaked: % totals visible', n;
    END IF;
END $$;

DO $$
DECLARE
    n integer;
BEGIN
    UPDATE public.orders SET status = 'hacked'
    WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
    GET DIAGNOSTICS n = ROW_COUNT;
    IF n <> 0 THEN
        RAISE EXCEPTION 'cross tenant update changed % rows', n;
    END IF;
END $$;

DO $$
BEGIN
    INSERT INTO public.orders (id, tenant_id, user_id, status, total_cents)
    VALUES ('cccccccc-cccc-cccc-cccc-cccccccccccc',
            '22222222-2222-2222-2222-222222222222',
            'a1111111-1111-1111-1111-111111111111', 'pending', 1);
    RAISE EXCEPTION 'cross tenant insert succeeded';
EXCEPTION
    WHEN insufficient_privilege THEN NULL;
END $$;

DO $$
DECLARE
    n integer;
BEGIN
    DELETE FROM public.orders
    WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
    GET DIAGNOSTICS n = ROW_COUNT;
    IF n <> 0 THEN
        RAISE EXCEPTION 'cross tenant delete changed % rows', n;
    END IF;
END $$;

-- Back as owner with tenant B context: the row must be untouched.
RESET ROLE;
SELECT set_config('app.tenant_id', '22222222-2222-2222-2222-222222222222', true);

DO $$
DECLARE
    v text;
BEGIN
    SELECT status INTO v FROM public.orders
    WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
    IF v <> 'pending' THEN
        RAISE EXCEPTION 'tenant B row changed during tenant A session: %', v;
    END IF;
END $$;

ROLLBACK;
