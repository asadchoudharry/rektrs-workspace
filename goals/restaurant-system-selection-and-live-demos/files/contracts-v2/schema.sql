-- REKTRS POS SAAS - LOCKED POSTGRESQL 16 SCHEMA v2.0 (SINGLE SOURCE OF TRUTH)
-- v2.0 supersedes v1 (kit contracts). Changes: see CHANGELOG-AND-PROTOCOL.md in this folder.
-- Rule: this file changes ONLY via the contract protocol in that document.
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 1. TENANCY & PLANS
CREATE TABLE tenants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    slug TEXT UNIQUE NOT NULL,
    plan TEXT NOT NULL DEFAULT 'starter', -- starter, growth, pro
    status TEXT NOT NULL DEFAULT 'active', -- trial, active, past_due, suspended
    tax_authority TEXT NOT NULL DEFAULT 'FBR', -- FBR, PRA, SRB, KPRA
    cash_tax_rate NUMERIC(5,2) NOT NULL DEFAULT 16.00,
    card_tax_rate NUMERIC(5,2) NOT NULL DEFAULT 8.00,
    sendqon_config JSONB DEFAULT '{}', -- {base_url, api_key_enc, default_sender_id, status: unverified|verified|error, verified_at}
    fiscal_config JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE branches (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    name TEXT NOT NULL,
    code TEXT NOT NULL, -- e.g. 'LHR01'
    is_central_kitchen BOOLEAN NOT NULL DEFAULT FALSE,
    royalty_percent NUMERIC(5,2) NOT NULL DEFAULT 0.00,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- V2: plan/subscription state + usage metering (superadmin plan gates read these)
CREATE TABLE tenant_subscriptions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    plan TEXT NOT NULL, -- starter, growth, pro
    status TEXT NOT NULL DEFAULT 'trial', -- trial, active, past_due, suspended, cancelled
    current_period_start TIMESTAMPTZ,
    current_period_end TIMESTAMPTZ,
    grace_until TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE usage_counters (
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    metric TEXT NOT NULL, -- orders, tills, branches, whatsapp_messages
    period TEXT NOT NULL, -- '2026-12' (monthly)
    value BIGINT NOT NULL DEFAULT 0,
    PRIMARY KEY (tenant_id, metric, period)
);

-- 2. USERS & RBAC
-- V2: owner/manager-grade login added. PIN is for shared-device staff only;
-- email+password (or Rektrs ID SSO) is required for owner/manager/admin roles.
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID REFERENCES branches(id),
    name TEXT NOT NULL,
    role TEXT NOT NULL, -- owner, manager, cashier, waiter, chef, accountant, rider
    email TEXT, -- V2: login identity for owner/manager/accountant
    password_hash TEXT, -- V2: NULL for PIN-only staff accounts
    pin_hash TEXT NOT NULL,
    hourly_rate NUMERIC(10,2) DEFAULT 0,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    last_login_at TIMESTAMPTZ -- V2
);
CREATE UNIQUE INDEX users_tenant_email ON users (tenant_id, email) WHERE email IS NOT NULL;

-- V2: customers (udhaar ledger, loyalty, QR guest identity, reservations)
CREATE TABLE customers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    name TEXT NOT NULL,
    phone TEXT NOT NULL,
    email TEXT,
    credit_limit NUMERIC(12,2) NOT NULL DEFAULT 0, -- udhaar limit; 0 = no credit
    loyalty_points BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, phone)
);

-- V2: udhaar repayments received from a customer (AR movements; GL posts from these)
CREATE TABLE customer_payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID REFERENCES branches(id),
    customer_id UUID NOT NULL REFERENCES customers(id),
    amount NUMERIC(12,2) NOT NULL,
    method TEXT NOT NULL, -- CASH, CARD, RAAST, JAZZCASH, EASYPAISA
    received_by UUID REFERENCES users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. MENU & RECIPES (BOM)
CREATE TABLE menu_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    category TEXT NOT NULL,
    name TEXT NOT NULL,
    station TEXT NOT NULL, -- BBQ, KARAHI, FASTFOOD, BAR, DESSERT
    prep_time_sec INT NOT NULL DEFAULT 300,
    base_price NUMERIC(12,2) NOT NULL,
    is_86 BOOLEAN NOT NULL DEFAULT FALSE,
    modifiers JSONB DEFAULT '[]',
    image_url TEXT, -- V2
    barcode TEXT -- V2: packaged items scanned at till
);

-- V2: per-branch price override (price books); absence = base_price applies
CREATE TABLE menu_item_prices (
    menu_item_id UUID NOT NULL REFERENCES menu_items(id),
    branch_id UUID NOT NULL REFERENCES branches(id),
    price NUMERIC(12,2) NOT NULL,
    PRIMARY KEY (menu_item_id, branch_id)
);

CREATE TABLE inventory_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    name TEXT NOT NULL,
    unit TEXT NOT NULL, -- kg, g, pcs, ltr
    reorder_level NUMERIC(12,3) NOT NULL DEFAULT 0,
    avg_cost NUMERIC(12,4) NOT NULL DEFAULT 0
);

-- V2: per-branch reorder levels (tenant-level value above is the fallback)
CREATE TABLE branch_stock_settings (
    branch_id UUID NOT NULL REFERENCES branches(id),
    inventory_item_id UUID NOT NULL REFERENCES inventory_items(id),
    reorder_level NUMERIC(12,3) NOT NULL DEFAULT 0,
    PRIMARY KEY (branch_id, inventory_item_id)
);

CREATE TABLE recipe_bom (
    menu_item_id UUID NOT NULL REFERENCES menu_items(id),
    inventory_item_id UUID NOT NULL REFERENCES inventory_items(id),
    qty_required NUMERIC(12,4) NOT NULL,
    wastage_pct NUMERIC(5,2) NOT NULL DEFAULT 0,
    PRIMARY KEY (menu_item_id, inventory_item_id)
);

-- 4. IMMUTABLE STOCK LEDGER
CREATE TABLE stock_ledger (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID NOT NULL REFERENCES branches(id),
    inventory_item_id UUID NOT NULL REFERENCES inventory_items(id),
    entry_type TEXT NOT NULL, -- PURCHASE_IN, SALE_OUT, TRANSFER_OUT, TRANSFER_IN, WASTAGE, ADJUSTMENT, PRODUCTION_IN, PRODUCTION_OUT
    qty_delta NUMERIC(12,4) NOT NULL,
    unit_cost NUMERIC(12,4) NOT NULL,
    ref_id UUID,
    created_by UUID REFERENCES users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- V2: purchasing (suppliers, PO, GRN, supplier invoices for 3-way matching)
CREATE TABLE suppliers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    name TEXT NOT NULL,
    phone TEXT,
    email TEXT,
    address TEXT,
    tax_no TEXT,
    active BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE purchase_orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID NOT NULL REFERENCES branches(id),
    supplier_id UUID NOT NULL REFERENCES suppliers(id),
    status TEXT NOT NULL DEFAULT 'DRAFT', -- DRAFT, APPROVED, PARTIALLY_RECEIVED, COMPLETED, CANCELLED
    total_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
    created_by UUID REFERENCES users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE po_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    po_id UUID NOT NULL REFERENCES purchase_orders(id),
    inventory_item_id UUID NOT NULL REFERENCES inventory_items(id),
    qty_ordered NUMERIC(12,3) NOT NULL,
    qty_received NUMERIC(12,3) NOT NULL DEFAULT 0,
    unit_cost NUMERIC(12,4) NOT NULL DEFAULT 0
);

CREATE TABLE goods_receipts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    po_id UUID NOT NULL REFERENCES purchase_orders(id),
    branch_id UUID NOT NULL REFERENCES branches(id),
    received_by UUID REFERENCES users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE grn_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    grn_id UUID NOT NULL REFERENCES goods_receipts(id),
    po_item_id UUID NOT NULL REFERENCES po_items(id),
    qty_received NUMERIC(12,3) NOT NULL,
    unit_cost NUMERIC(12,4) NOT NULL,
    batch_no TEXT,
    expiry_date DATE
);

CREATE TABLE supplier_invoices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    supplier_id UUID NOT NULL REFERENCES suppliers(id),
    grn_id UUID REFERENCES goods_receipts(id),
    invoice_no TEXT NOT NULL,
    amount NUMERIC(12,2) NOT NULL,
    due_date DATE,
    status TEXT NOT NULL DEFAULT 'UNPAID' -- UNPAID, PARTIALLY_PAID, PAID
);

-- V2: semi-finished batch production (marination, sauces, dough)
CREATE TABLE production_batches (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID NOT NULL REFERENCES branches(id),
    output_inventory_item_id UUID NOT NULL REFERENCES inventory_items(id),
    qty_produced NUMERIC(12,3) NOT NULL,
    created_by UUID REFERENCES users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE production_inputs (
    batch_id UUID NOT NULL REFERENCES production_batches(id),
    inventory_item_id UUID NOT NULL REFERENCES inventory_items(id),
    qty_used NUMERIC(12,4) NOT NULL,
    PRIMARY KEY (batch_id, inventory_item_id)
);

-- V2: central-kitchen / inter-branch transfers (in-transit states)
CREATE TABLE branch_transfers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    from_branch_id UUID NOT NULL REFERENCES branches(id),
    to_branch_id UUID NOT NULL REFERENCES branches(id),
    status TEXT NOT NULL DEFAULT 'DISPATCHED', -- DISPATCHED, RECEIVED, CANCELLED
    created_by UUID REFERENCES users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE transfer_items (
    transfer_id UUID NOT NULL REFERENCES branch_transfers(id),
    inventory_item_id UUID NOT NULL REFERENCES inventory_items(id),
    qty NUMERIC(12,3) NOT NULL,
    PRIMARY KEY (transfer_id, inventory_item_id)
);

-- 5. FLOOR, TABLES & RESERVATIONS (V2)
CREATE TABLE dining_tables (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID NOT NULL REFERENCES branches(id),
    area TEXT NOT NULL DEFAULT 'Main', -- hall / terrace / family
    table_no TEXT NOT NULL,
    seats INT NOT NULL DEFAULT 4,
    pos_x INT NOT NULL DEFAULT 0,
    pos_y INT NOT NULL DEFAULT 0,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (branch_id, table_no)
);

CREATE TABLE reservations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID NOT NULL REFERENCES branches(id),
    customer_id UUID REFERENCES customers(id),
    guest_name TEXT NOT NULL,
    phone TEXT,
    table_id UUID REFERENCES dining_tables(id),
    reserved_at TIMESTAMPTZ NOT NULL,
    party_size INT NOT NULL DEFAULT 2,
    status TEXT NOT NULL DEFAULT 'BOOKED', -- BOOKED, SEATED, CANCELLED, NO_SHOW
    notes TEXT
);

-- 6. SHIFTS & DRAWER SESSIONS (V2)
CREATE TABLE shifts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID NOT NULL REFERENCES branches(id),
    register_no TEXT NOT NULL,
    opened_by UUID NOT NULL REFERENCES users(id),
    opened_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    opening_float NUMERIC(12,2) NOT NULL DEFAULT 0,
    closed_by UUID REFERENCES users(id),
    closed_at TIMESTAMPTZ,
    closing_counted NUMERIC(12,2), -- blind count
    expected_amount NUMERIC(12,2),
    variance NUMERIC(12,2),
    z_journal_id UUID, -- gl_journal_entries.id of the Z posting
    status TEXT NOT NULL DEFAULT 'OPEN' -- OPEN, CLOSED
);

-- 7. ORDERS, DYNAMIC TAX & PAYMENTS
CREATE TABLE orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID NOT NULL REFERENCES branches(id),
    customer_id UUID REFERENCES customers(id), -- V2: udhaar/loyalty/QR guest link
    shift_id UUID REFERENCES shifts(id), -- V2
    invoice_no TEXT NOT NULL, -- Pre-allocated prefix e.g. LHR01-T1-0001
    order_type TEXT NOT NULL, -- DINE_IN, TAKEAWAY, DELIVERY, CALL_CENTER, FOODPANDA, QR_GUEST
    table_no TEXT,
    status TEXT NOT NULL DEFAULT 'OPEN', -- OPEN, PREPARING, READY, SERVED, PAID, VOID
    subtotal NUMERIC(12,2) NOT NULL DEFAULT 0,
    discount_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
    tax_rate_applied NUMERIC(5,2) NOT NULL DEFAULT 16.00,
    tax_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
    total_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
    payment_method TEXT, -- CASH, CARD, RAAST, JAZZCASH, EASYPAISA, UDHAAR, SPLIT (summary only; rows live in order_payments)
    fiscal_invoice_no TEXT,
    fiscal_qr_payload TEXT,
    void_reason TEXT, -- V2
    voided_by UUID REFERENCES users(id), -- V2: manager who approved the void
    idempotency_key TEXT UNIQUE NOT NULL,
    created_by UUID REFERENCES users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- V2: per-tender payment rows (split tender + proportional split tax read these)
CREATE TABLE order_payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    order_id UUID NOT NULL REFERENCES orders(id),
    method TEXT NOT NULL, -- CASH, CARD, RAAST, JAZZCASH, EASYPAISA, UDHAAR, GIFT_CARD
    amount NUMERIC(12,2) NOT NULL,
    tax_rate_applied NUMERIC(5,2) NOT NULL, -- rate for THIS tender (cash vs card rule)
    reference TEXT, -- wallet txn id / card terminal ref
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE order_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id), -- V2: direct RLS (KDS reads items directly)
    order_id UUID NOT NULL REFERENCES orders(id),
    menu_item_id UUID NOT NULL REFERENCES menu_items(id),
    station TEXT NOT NULL,
    course INT NOT NULL DEFAULT 1, -- 1=Starter, 2=Main, 3=Dessert
    qty NUMERIC(10,3) NOT NULL,
    unit_price NUMERIC(12,2) NOT NULL,
    modifiers JSONB DEFAULT '[]',
    kds_status TEXT NOT NULL DEFAULT 'NEW', -- HOLD, NEW, PREPARING, READY, SERVED
    fire_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- V2: cloud-side record of offline invoice sequence ranges handed to edge bridges
CREATE TABLE sequence_allocations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID NOT NULL REFERENCES branches(id),
    till_no TEXT NOT NULL,
    range_start BIGINT NOT NULL,
    range_end BIGINT NOT NULL,
    allocated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 8. DOUBLE-ENTRY ACCOUNTING LEDGER
CREATE TABLE gl_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    code TEXT NOT NULL, -- 1001 Cash, 1002 Bank/Card, 1100 Udhaar AR, 2100 Tax Payable, 4001 Sales, 5001 COGS
    name TEXT NOT NULL,
    account_type TEXT NOT NULL -- ASSET, LIABILITY, EQUITY, REVENUE, EXPENSE
);

CREATE TABLE gl_journal_entries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID REFERENCES branches(id),
    ref_type TEXT NOT NULL, -- Z_REPORT, PURCHASE, PAYROLL, ROYALTY, AGGREGATOR
    ref_id UUID,
    description TEXT NOT NULL,
    posted_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE gl_journal_lines (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id), -- V2: direct RLS (trial balance reads lines directly)
    journal_id UUID NOT NULL REFERENCES gl_journal_entries(id),
    account_id UUID NOT NULL REFERENCES gl_accounts(id),
    debit NUMERIC(14,2) NOT NULL DEFAULT 0,
    credit NUMERIC(14,2) NOT NULL DEFAULT 0
);

-- 9. HR: ATTENDANCE, ROSTERS, PAYROLL (V2)
CREATE TABLE attendance (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID REFERENCES branches(id),
    user_id UUID NOT NULL REFERENCES users(id),
    clock_in TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    clock_out TIMESTAMPTZ,
    method TEXT NOT NULL DEFAULT 'PIN' -- PIN, NFC
);

CREATE TABLE rosters (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID NOT NULL REFERENCES branches(id),
    user_id UUID NOT NULL REFERENCES users(id),
    shift_date DATE NOT NULL,
    start_time TIME NOT NULL,
    end_time TIME NOT NULL
);

CREATE TABLE payroll_runs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID REFERENCES branches(id),
    period_start DATE NOT NULL,
    period_end DATE NOT NULL,
    status TEXT NOT NULL DEFAULT 'DRAFT', -- DRAFT, APPROVED, PAID
    journal_id UUID, -- gl_journal_entries.id once posted
    created_by UUID REFERENCES users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE payroll_lines (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    run_id UUID NOT NULL REFERENCES payroll_runs(id),
    user_id UUID NOT NULL REFERENCES users(id),
    base_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
    overtime_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
    tips_share NUMERIC(12,2) NOT NULL DEFAULT 0,
    deductions NUMERIC(12,2) NOT NULL DEFAULT 0,
    net_amount NUMERIC(12,2) NOT NULL DEFAULT 0
);

-- 10. AUDIT LOG (V2) — voids, comps, discounts, price/stock changes, impersonation
CREATE TABLE audit_log (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID REFERENCES branches(id),
    user_id UUID REFERENCES users(id),
    action TEXT NOT NULL, -- VOID_ORDER, COMP_ITEM, DISCOUNT_OVERRIDE, PRICE_CHANGE, STOCK_ADJUST, IMPERSONATE, ...
    entity_type TEXT NOT NULL,
    entity_id UUID,
    before JSONB,
    after JSONB,
    reason TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 11. NOTIFICATIONS (V2) — Sendqon WhatsApp/SMS dispatch log (see SENDQON-INTEGRATION-SPEC.md)
CREATE TABLE notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID REFERENCES branches(id),
    channel TEXT NOT NULL DEFAULT 'SENDQON_WHATSAPP', -- SENDQON_WHATSAPP, SENDQON_SMS
    kind TEXT NOT NULL, -- RECEIPT, ORDER_READY, RESERVATION_REMINDER, Z_DIGEST, LOW_STOCK, WINBACK, UDHAAR_REMINDER
    recipient_phone TEXT NOT NULL,
    customer_id UUID REFERENCES customers(id),
    order_id UUID REFERENCES orders(id),
    template_key TEXT NOT NULL,
    payload JSONB DEFAULT '{}',
    status TEXT NOT NULL DEFAULT 'QUEUED', -- QUEUED, SENT, DELIVERED, FAILED
    provider_msg_id TEXT,
    attempts INT NOT NULL DEFAULT 0,
    last_error TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    sent_at TIMESTAMPTZ
);
-- exactly-once guard: one RECEIPT per order, one Z_DIGEST per shift
CREATE UNIQUE INDEX notifications_once_receipt ON notifications (order_id, kind) WHERE kind = 'RECEIPT';

CREATE TABLE notification_templates (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    kind TEXT NOT NULL,
    language TEXT NOT NULL DEFAULT 'en', -- en, ur
    body TEXT NOT NULL, -- placeholders: {restaurant} {invoice_no} {total} {table} {name} {link}
    active BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (tenant_id, kind, language)
);

-- ENABLE RLS ON ALL TENANT TABLES
ALTER TABLE branches ENABLE ROW LEVEL SECURITY;
ALTER TABLE tenant_subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE usage_counters ENABLE ROW LEVEL SECURITY;
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE customer_payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE menu_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE inventory_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE stock_ledger ENABLE ROW LEVEL SECURITY;
ALTER TABLE suppliers ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchase_orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE goods_receipts ENABLE ROW LEVEL SECURITY;
ALTER TABLE supplier_invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE production_batches ENABLE ROW LEVEL SECURITY;
ALTER TABLE branch_transfers ENABLE ROW LEVEL SECURITY;
ALTER TABLE dining_tables ENABLE ROW LEVEL SECURITY;
ALTER TABLE reservations ENABLE ROW LEVEL SECURITY;
ALTER TABLE shifts ENABLE ROW LEVEL SECURITY;
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE sequence_allocations ENABLE ROW LEVEL SECURITY;
ALTER TABLE gl_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE gl_journal_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE gl_journal_lines ENABLE ROW LEVEL SECURITY;
ALTER TABLE attendance ENABLE ROW LEVEL SECURITY;
ALTER TABLE rosters ENABLE ROW LEVEL SECURITY;
ALTER TABLE payroll_runs ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_templates ENABLE ROW LEVEL SECURITY;

-- Child tables reached only via an RLS'd parent (no direct policy by design):
-- recipe_bom (via menu_items), po_items (via purchase_orders), grn_items (via goods_receipts),
-- production_inputs (via production_batches), transfer_items (via branch_transfers),
-- payroll_lines (via payroll_runs), menu_item_prices (via menu_items), branch_stock_settings (via branches).

CREATE POLICY tenant_isolation_branches ON branches USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_tenant_subscriptions ON tenant_subscriptions USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_usage_counters ON usage_counters USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_users ON users USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_customers ON customers USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_customer_payments ON customer_payments USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_menu_items ON menu_items USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_inventory_items ON inventory_items USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_stock_ledger ON stock_ledger USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_suppliers ON suppliers USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_purchase_orders ON purchase_orders USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_goods_receipts ON goods_receipts USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_supplier_invoices ON supplier_invoices USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_production_batches ON production_batches USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_branch_transfers ON branch_transfers USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_dining_tables ON dining_tables USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_reservations ON reservations USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_shifts ON shifts USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_orders ON orders USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_order_payments ON order_payments USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_order_items ON order_items USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_sequence_allocations ON sequence_allocations USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_gl_accounts ON gl_accounts USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_gl_journal_entries ON gl_journal_entries USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_gl_journal_lines ON gl_journal_lines USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_attendance ON attendance USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_rosters ON rosters USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_payroll_runs ON payroll_runs USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_audit_log ON audit_log USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_notifications ON notifications USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
CREATE POLICY tenant_isolation_notification_templates ON notification_templates USING (tenant_id = current_setting('app.current_tenant_id')::UUID);
