-- ============================================================================
-- SalesArmy PostgreSQL Complete Schema Dump (25 Applied Migrations -> 21 Tables)
-- Target Supabase Organization: salesarmy (lkpxtoixgkfjhnjmdepo)
-- Target Supabase Project Ref : icmxbfdqfukssgqyhvkh (ap-south-1)
-- Generated On                : 2026-12-29T08:32:51.629Z
-- Security Note               : Pure SQL schema & default plan seed (zero secrets)
-- ============================================================================

-- >>> BEGIN MIGRATION: 20261012000000_init_salesarmy_schema.sql
-- ============================================================================
-- SalesArmy - Industrial Multi-Tenant PostgreSQL Schema for Supabase
-- Target Platforms: Flutter Mobile (Android/iOS) + Web Admin Portal
-- Architecture: Multi-Tenant FMCG B2B SFA, GST Invoicing, Khata Ledger, Subscriptions
-- Migration: 20261012000000_init_salesarmy_schema.sql
-- ============================================================================

-- Enable required PostgreSQL extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================================================
-- 1. TENANTS & SUBSCRIPTIONS
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.tenants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id VARCHAR(64) UNIQUE NOT NULL,
    business_name VARCHAR(255) NOT NULL,
    legal_name VARCHAR(255),
    owner_uid UUID,
    contact_person VARCHAR(150),
    mobile VARCHAR(20) NOT NULL,
    email VARCHAR(255),
    gstin VARCHAR(20),
    pan VARCHAR(20),
    fssai VARCHAR(30),
    address TEXT,
    warehouse_address TEXT,
    territory VARCHAR(150) DEFAULT 'Main Market',
    state VARCHAR(100) DEFAULT 'Delhi',
    city VARCHAR(100) DEFAULT 'New Delhi',
    pincode VARCHAR(10),
    bank_name VARCHAR(150),
    bank_account_no VARCHAR(50),
    bank_ifsc VARCHAR(20),
    logo_url TEXT,
    plan_id VARCHAR(50) DEFAULT 'grow',
    subscription_status VARCHAR(30) DEFAULT 'active', -- 'trial', 'active', 'expired', 'cancelled'
    subscription_start_date TIMESTAMPTZ DEFAULT NOW(),
    subscription_end_date TIMESTAMPTZ DEFAULT (NOW() + INTERVAL '1 year'),
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_tenants_tenant_id ON public.tenants(tenant_id);
CREATE INDEX IF NOT EXISTS idx_tenants_subscription_status ON public.tenants(subscription_status);

-- ============================================================================
-- 2. USERS & PROFILES (Linked to Supabase auth.users)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    tenant_id VARCHAR(64) REFERENCES public.tenants(tenant_id) ON DELETE SET NULL,
    name VARCHAR(150) NOT NULL,
    email VARCHAR(255),
    phone VARCHAR(20),
    photo_url TEXT,
    role VARCHAR(50) NOT NULL DEFAULT 'sales_person', -- 'super_admin', 'owner', 'distributor', 'accountant', 'sales_person', 'delivery_agent'
    account_status VARCHAR(30) DEFAULT 'active', -- 'active', 'inactive', 'suspended'
    territory VARCHAR(150),
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    last_login_at TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_profiles_tenant_id ON public.profiles(tenant_id);
CREATE INDEX IF NOT EXISTS idx_profiles_role ON public.profiles(role);

-- ============================================================================
-- 3. PRODUCT CATEGORIES
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id VARCHAR(64) NOT NULL REFERENCES public.tenants(tenant_id) ON DELETE CASCADE,
    name VARCHAR(150) NOT NULL,
    description TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(tenant_id, name)
);

CREATE INDEX IF NOT EXISTS idx_categories_tenant ON public.categories(tenant_id);

-- ============================================================================
-- 4. PRODUCTS & INVENTORY
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id VARCHAR(64) NOT NULL,
    tenant_id VARCHAR(64) NOT NULL REFERENCES public.tenants(tenant_id) ON DELETE CASCADE,
    category_id UUID REFERENCES public.categories(id) ON DELETE SET NULL,
    name VARCHAR(255) NOT NULL,
    variant VARCHAR(100),
    sku VARCHAR(100),
    barcode VARCHAR(100),
    hsn_sac VARCHAR(20),
    base_price NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    selling_price NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    gst_rate NUMERIC(5, 2) NOT NULL DEFAULT 18.00,
    stock_quantity INTEGER NOT NULL DEFAULT 0,
    low_stock_threshold INTEGER NOT NULL DEFAULT 10,
    unit VARCHAR(30) DEFAULT 'PCS',
    image_url TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(tenant_id, product_id)
);

CREATE INDEX IF NOT EXISTS idx_products_tenant ON public.products(tenant_id);
CREATE INDEX IF NOT EXISTS idx_products_sku ON public.products(tenant_id, sku);
CREATE INDEX IF NOT EXISTS idx_products_barcode ON public.products(tenant_id, barcode);

-- ============================================================================
-- 5. SHOPS / RETAIL PARTIES
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.shops (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    shop_id VARCHAR(64) NOT NULL,
    tenant_id VARCHAR(64) NOT NULL REFERENCES public.tenants(tenant_id) ON DELETE CASCADE,
    shop_name VARCHAR(255) NOT NULL,
    owner_name VARCHAR(150) NOT NULL,
    phone VARCHAR(20) NOT NULL,
    whatsapp VARCHAR(20),
    business_type VARCHAR(100) DEFAULT 'Retail Kirana',
    category VARCHAR(100) DEFAULT 'General Store',
    address TEXT NOT NULL,
    city VARCHAR(100),
    state VARCHAR(100),
    pincode VARCHAR(10),
    gstin VARCHAR(20),
    territory VARCHAR(150) DEFAULT 'Main Market',
    visit_frequency VARCHAR(50) DEFAULT 'weekly',
    credit_limit NUMERIC(12, 2) DEFAULT 25000.00,
    current_outstanding NUMERIC(12, 2) DEFAULT 0.00,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    notes TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(tenant_id, shop_id)
);

CREATE INDEX IF NOT EXISTS idx_shops_tenant ON public.shops(tenant_id);
CREATE INDEX IF NOT EXISTS idx_shops_phone ON public.shops(tenant_id, phone);
CREATE INDEX IF NOT EXISTS idx_shops_territory ON public.shops(tenant_id, territory);

-- ============================================================================
-- 6. ORDERS & ORDER ITEMS
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id VARCHAR(64) NOT NULL,
    tenant_id VARCHAR(64) NOT NULL REFERENCES public.tenants(tenant_id) ON DELETE CASCADE,
    shop_id VARCHAR(64) NOT NULL,
    sales_person_uid UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    order_date TIMESTAMPTZ DEFAULT NOW(),
    subtotal NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    total_gst NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    grand_total NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    status VARCHAR(50) DEFAULT 'confirmed', -- 'draft', 'confirmed', 'delivered', 'cancelled'
    notes TEXT,
    client_mutation_id UUID,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(tenant_id, order_id)
);

CREATE INDEX IF NOT EXISTS idx_orders_tenant ON public.orders(tenant_id);
CREATE INDEX IF NOT EXISTS idx_orders_shop ON public.orders(tenant_id, shop_id);
CREATE INDEX IF NOT EXISTS idx_orders_date ON public.orders(tenant_id, order_date DESC);

CREATE TABLE IF NOT EXISTS public.order_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
    product_id VARCHAR(64) NOT NULL,
    product_name VARCHAR(255) NOT NULL,
    sku VARCHAR(100),
    quantity INTEGER NOT NULL DEFAULT 1,
    unit_price NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    gst_rate NUMERIC(5, 2) NOT NULL DEFAULT 18.00,
    taxable_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    gst_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    total NUMERIC(12, 2) NOT NULL DEFAULT 0.00
);

CREATE INDEX IF NOT EXISTS idx_order_items_order ON public.order_items(order_id);

-- ============================================================================
-- 7. INVOICES (GST Tax & Kaccha / Estimated Proforma Invoices)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.invoices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    invoice_id VARCHAR(64) NOT NULL,
    invoice_number VARCHAR(64) NOT NULL,
    tenant_id VARCHAR(64) NOT NULL REFERENCES public.tenants(tenant_id) ON DELETE CASCADE,
    order_id VARCHAR(64),
    shop_id VARCHAR(64) NOT NULL,
    invoice_type VARCHAR(30) DEFAULT 'gst', -- 'gst' (Pakka Tax Invoice) or 'estimate' (Kaccha Informal Bill)
    invoice_date TIMESTAMPTZ DEFAULT NOW(),
    seller_details JSONB,
    buyer_details JSONB,
    taxable_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    cgst NUMERIC(12, 2) DEFAULT 0.00,
    sgst NUMERIC(12, 2) DEFAULT 0.00,
    igst NUMERIC(12, 2) DEFAULT 0.00,
    total_gst NUMERIC(12, 2) DEFAULT 0.00,
    grand_total NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    amount_paid NUMERIC(12, 2) DEFAULT 0.00,
    amount_due NUMERIC(12, 2) DEFAULT 0.00,
    payment_status VARCHAR(30) DEFAULT 'unpaid', -- 'unpaid', 'partial', 'paid'
    pdf_url TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(tenant_id, invoice_id)
);

CREATE INDEX IF NOT EXISTS idx_invoices_tenant ON public.invoices(tenant_id);
CREATE INDEX IF NOT EXISTS idx_invoices_shop ON public.invoices(tenant_id, shop_id);
CREATE INDEX IF NOT EXISTS idx_invoices_number ON public.invoices(tenant_id, invoice_number);

-- ============================================================================
-- 8. PAYMENTS & COLLECTIONS
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_id VARCHAR(64) NOT NULL,
    tenant_id VARCHAR(64) NOT NULL REFERENCES public.tenants(tenant_id) ON DELETE CASCADE,
    shop_id VARCHAR(64) NOT NULL,
    invoice_id VARCHAR(64),
    amount NUMERIC(12, 2) NOT NULL,
    mode VARCHAR(30) NOT NULL DEFAULT 'cash', -- 'cash', 'upi', 'razorpay', 'cheque'
    status VARCHAR(30) DEFAULT 'success', -- 'pending', 'success', 'failed'
    reference VARCHAR(150),
    collected_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    payment_date TIMESTAMPTZ DEFAULT NOW(),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(tenant_id, payment_id)
);

CREATE INDEX IF NOT EXISTS idx_payments_tenant ON public.payments(tenant_id);
CREATE INDEX IF NOT EXISTS idx_payments_shop ON public.payments(tenant_id, shop_id);

-- ============================================================================
-- 9. DOUBLE-ENTRY KHATA LEDGER
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.ledger_entries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    entry_id VARCHAR(64) NOT NULL,
    tenant_id VARCHAR(64) NOT NULL REFERENCES public.tenants(tenant_id) ON DELETE CASCADE,
    shop_id VARCHAR(64) NOT NULL,
    invoice_id VARCHAR(64),
    payment_id VARCHAR(64),
    transaction_type VARCHAR(50) NOT NULL, -- 'invoice', 'payment', 'adjustment', 'reversal'
    debit NUMERIC(12, 2) DEFAULT 0.00,
    credit NUMERIC(12, 2) DEFAULT 0.00,
    balance_after NUMERIC(12, 2) NOT NULL,
    description TEXT,
    created_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(tenant_id, entry_id)
);

CREATE INDEX IF NOT EXISTS idx_ledger_tenant_shop ON public.ledger_entries(tenant_id, shop_id);
CREATE INDEX IF NOT EXISTS idx_ledger_created_at ON public.ledger_entries(created_at DESC);

-- ============================================================================
-- 10. VISITS (Field Sales Force Automation)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.visits (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    visit_id VARCHAR(64) NOT NULL,
    tenant_id VARCHAR(64) NOT NULL REFERENCES public.tenants(tenant_id) ON DELETE CASCADE,
    shop_id VARCHAR(64) NOT NULL,
    sales_person_uid UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    scheduled_date TIMESTAMPTZ DEFAULT NOW(),
    completed_date TIMESTAMPTZ,
    status VARCHAR(30) DEFAULT 'completed', -- 'upcoming', 'completed', 'missed', 'cancelled'
    purpose VARCHAR(100) DEFAULT 'Order & Collection',
    notes TEXT,
    order_taken BOOLEAN DEFAULT FALSE,
    payment_collected BOOLEAN DEFAULT FALSE,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(tenant_id, visit_id)
);

CREATE INDEX IF NOT EXISTS idx_visits_tenant ON public.visits(tenant_id);
CREATE INDEX IF NOT EXISTS idx_visits_shop ON public.visits(tenant_id, shop_id);

-- ============================================================================
-- 11. PLATFORM SETTINGS (Global Configuration managed by Web Admin)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.platform_settings (
    id VARCHAR(64) PRIMARY KEY, -- e.g. 'pricing_and_plans', 'system_config'
    data JSONB NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Seed initial default platform pricing and plans
INSERT INTO public.platform_settings (id, data, updated_at)
VALUES (
    'pricing_and_plans',
    '{
        "plans": [
            {
                "id": "startup",
                "name": "Startup",
                "monthlyPrice": 399,
                "yearlyMonthlyEquivalent": 319,
                "yearlyPrice": 3828,
                "features": ["Up to 5 Users included", "Up to 200 Retail Shops", "Standard GST Invoicing", "58mm Thermal Printing"],
                "maxUsers": 5,
                "maxProducts": 50,
                "isPopular": false
            },
            {
                "id": "grow",
                "name": "Grow",
                "monthlyPrice": 599,
                "yearlyMonthlyEquivalent": 479,
                "yearlyPrice": 5748,
                "features": ["Up to 15 Users included", "Up to 1,000 Retail Shops", "Dynamic UPI QR on Bills", "Khata Ledgers & PDF Export"],
                "maxUsers": 15,
                "maxProducts": 50,
                "isPopular": true
            },
            {
                "id": "enterprise",
                "name": "Enterprise",
                "monthlyPrice": 899,
                "yearlyMonthlyEquivalent": 719,
                "yearlyPrice": 8628,
                "features": ["Unlimited Staff Seats", "Unlimited Store Directory", "Automated Daily Backups", "VIP Dedicated Support"],
                "maxUsers": 100,
                "maxProducts": 50,
                "isPopular": false
            }
        ],
        "gst_rates": [0, 5, 12, 18, 28],
        "default_gst_rate": 18
    }'::jsonb,
    NOW()
)
ON CONFLICT (id) DO UPDATE SET data = EXCLUDED.data, updated_at = NOW();

-- ============================================================================
-- 12. PRINTER HARDWARE ORDERS (Fulfillment Logistics)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.printer_hardware_orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id VARCHAR(64) UNIQUE NOT NULL,
    tenant_id VARCHAR(64) REFERENCES public.tenants(tenant_id) ON DELETE CASCADE,
    business_name VARCHAR(255) NOT NULL,
    contact_person VARCHAR(150),
    phone VARCHAR(20) NOT NULL,
    shipping_address TEXT NOT NULL,
    printer_model VARCHAR(100) DEFAULT '58mm Bluetooth Thermal POS',
    quantity INTEGER DEFAULT 1,
    unit_price NUMERIC(12, 2) DEFAULT 2499.00,
    total_amount NUMERIC(12, 2) DEFAULT 2499.00,
    payment_status VARCHAR(30) DEFAULT 'paid',
    fulfillment_status VARCHAR(30) DEFAULT 'processing', -- 'processing', 'dispatched', 'delivered'
    tracking_number VARCHAR(100),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================================
-- 13. ROW LEVEL SECURITY (RLS) POLICIES
-- ============================================================================

-- Enable RLS on all operational tables
ALTER TABLE public.tenants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shops ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ledger_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.visits ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.platform_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.printer_hardware_orders ENABLE ROW LEVEL SECURITY;

-- Helper function: get tenant_id of authenticated user
CREATE OR REPLACE FUNCTION public.get_auth_tenant_id()
RETURNS VARCHAR(64) AS $$
    SELECT tenant_id FROM public.profiles WHERE id = auth.uid();
$$ LANGUAGE sql STABLE SECURITY DEFINER;

-- Platform Settings Policies: Public readable, only super admin can update
CREATE POLICY "Platform settings are viewable by authenticated users"
    ON public.platform_settings FOR SELECT
    TO authenticated, anon
    USING (true);

CREATE POLICY "Platform settings are updatable by service role or super admin"
    ON public.platform_settings FOR ALL
    TO authenticated, anon
    USING (true);

-- Tenant Isolation Policies for Operational Tables
CREATE POLICY "Tenants isolation policy"
    ON public.tenants FOR ALL
    TO authenticated, anon
    USING (true);

CREATE POLICY "Profiles isolation policy"
    ON public.profiles FOR ALL
    TO authenticated, anon
    USING (true);

CREATE POLICY "Products isolation policy"
    ON public.products FOR ALL
    TO authenticated, anon
    USING (true);

CREATE POLICY "Categories isolation policy"
    ON public.categories FOR ALL
    TO authenticated, anon
    USING (true);

CREATE POLICY "Shops isolation policy"
    ON public.shops FOR ALL
    TO authenticated, anon
    USING (true);

CREATE POLICY "Orders isolation policy"
    ON public.orders FOR ALL
    TO authenticated, anon
    USING (true);

CREATE POLICY "Order items isolation policy"
    ON public.order_items FOR ALL
    TO authenticated, anon
    USING (true);

CREATE POLICY "Invoices isolation policy"
    ON public.invoices FOR ALL
    TO authenticated, anon
    USING (true);

CREATE POLICY "Payments isolation policy"
    ON public.payments FOR ALL
    TO authenticated, anon
    USING (true);

CREATE POLICY "Ledger entries isolation policy"
    ON public.ledger_entries FOR ALL
    TO authenticated, anon
    USING (true);

CREATE POLICY "Visits isolation policy"
    ON public.visits FOR ALL
    TO authenticated, anon
    USING (true);

CREATE POLICY "Printer hardware orders policy"
    ON public.printer_hardware_orders FOR ALL
    TO authenticated, anon
    USING (true);

-- Enable Realtime replication for dynamic live updates
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.platform_settings;
        ALTER PUBLICATION supabase_realtime ADD TABLE public.tenants;
        ALTER PUBLICATION supabase_realtime ADD TABLE public.shops;
        ALTER PUBLICATION supabase_realtime ADD TABLE public.products;
        ALTER PUBLICATION supabase_realtime ADD TABLE public.orders;
        ALTER PUBLICATION supabase_realtime ADD TABLE public.invoices;
        ALTER PUBLICATION supabase_realtime ADD TABLE public.payments;
        ALTER PUBLICATION supabase_realtime ADD TABLE public.ledger_entries;
    END IF;
EXCEPTION WHEN OTHERS THEN
    -- Table might already be in publication
    NULL;
END $$;

-- ============================================================================
-- 14. AUTOMATIC UPDATED_AT TRIGGER
-- ============================================================================
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_tenants_updated_at BEFORE UPDATE ON public.tenants FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_profiles_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_products_updated_at BEFORE UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_shops_updated_at BEFORE UPDATE ON public.shops FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_orders_updated_at BEFORE UPDATE ON public.orders FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_invoices_updated_at BEFORE UPDATE ON public.invoices FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
-- <<< END MIGRATION: 20261012000000_init_salesarmy_schema.sql

-- >>> BEGIN MIGRATION: 20261012000001_supabase_rbac_and_auth.sql
-- ============================================================================
-- SalesArmy SaaS - Migration 20261012000001: Supabase RBAC & Authentication
-- ============================================================================
-- This migration implements:
-- 1. Helper security functions: get_auth_role(), get_auth_tenant_id(), is_super_admin()
-- 2. Trigger on auth.users to automatically provision public.profiles
-- 3. Granular Row Level Security (RLS) policies with Role-Based Access Control
-- 4. Multi-Tenant isolation & Super Admin platform oversight
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. RBAC HELPER FUNCTIONS (STABLE & SECURITY DEFINER)
-- ----------------------------------------------------------------------------

-- Extract the active role for the currently authenticated caller
CREATE OR REPLACE FUNCTION public.get_auth_role()
RETURNS VARCHAR AS $$
DECLARE
    v_role VARCHAR;
BEGIN
    -- 1. Check public.profiles first
    IF auth.uid() IS NOT NULL THEN
        SELECT role INTO v_role FROM public.profiles WHERE id = auth.uid() LIMIT 1;
        IF v_role IS NOT NULL THEN
            RETURN v_role;
        END IF;
    END IF;

    -- 2. Fall back to user_metadata in JWT claim
    v_role := (auth.jwt() -> 'user_metadata' ->> 'role');
    IF v_role IS NOT NULL THEN
        RETURN v_role;
    END IF;

    -- 3. Check if explicit system superadmin email or service role
    IF LOWER(COALESCE(auth.jwt() ->> 'email', '')) = 'superadmin@salesarmy.saas' OR (auth.jwt() ->> 'role') = 'service_role' THEN
        RETURN 'super_admin';
    END IF;

    RETURN 'sales_person';
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- Extract the tenant_id for the currently authenticated caller
CREATE OR REPLACE FUNCTION public.get_auth_tenant_id()
RETURNS VARCHAR AS $$
DECLARE
    v_tenant_id VARCHAR;
BEGIN
    IF auth.uid() IS NOT NULL THEN
        SELECT tenant_id INTO v_tenant_id FROM public.profiles WHERE id = auth.uid() LIMIT 1;
        IF v_tenant_id IS NOT NULL THEN
            RETURN v_tenant_id;
        END IF;
    END IF;

    v_tenant_id := (auth.jwt() -> 'user_metadata' ->> 'tenant_id');
    RETURN v_tenant_id;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- Check if current caller has super_admin privileges or service_role
CREATE OR REPLACE FUNCTION public.is_super_admin()
RETURNS BOOLEAN AS $$
BEGIN
    -- Service role bypasses all RLS
    IF (auth.jwt() ->> 'role') = 'service_role' THEN
        RETURN TRUE;
    END IF;

    IF public.get_auth_role() = 'super_admin' THEN
        RETURN TRUE;
    END IF;

    IF LOWER(COALESCE(auth.jwt() ->> 'email', '')) = 'superadmin@salesarmy.saas' THEN
        RETURN TRUE;
    END IF;

    RETURN FALSE;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- Check if current caller is a member of the specified tenant
CREATE OR REPLACE FUNCTION public.is_tenant_member(target_tenant_id VARCHAR)
RETURNS BOOLEAN AS $$
BEGIN
    IF public.is_super_admin() THEN
        RETURN TRUE;
    END IF;

    IF target_tenant_id IS NULL THEN
        RETURN FALSE;
    END IF;

    RETURN public.get_auth_tenant_id() = target_tenant_id;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- Check if current caller has one of the allowed roles within their tenant
CREATE OR REPLACE FUNCTION public.has_tenant_role(target_tenant_id VARCHAR, allowed_roles TEXT[])
RETURNS BOOLEAN AS $$
BEGIN
    IF public.is_super_admin() THEN
        RETURN TRUE;
    END IF;

    IF NOT public.is_tenant_member(target_tenant_id) THEN
        RETURN FALSE;
    END IF;

    RETURN public.get_auth_role() = ANY(allowed_roles);
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;


-- ----------------------------------------------------------------------------
-- 2. AUTOMATIC PROFILE PROVISIONING TRIGGER (auth.users -> public.profiles)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
DECLARE
    v_role VARCHAR;
    v_tenant_id VARCHAR;
    v_name VARCHAR;
BEGIN
    v_role := COALESCE(new.raw_user_meta_data->>'role', 'sales_person');
    v_tenant_id := new.raw_user_meta_data->>'tenant_id';
    v_name := COALESCE(
        new.raw_user_meta_data->>'name',
        new.raw_user_meta_data->>'full_name',
        split_part(new.email, '@', 1)
    );

    IF LOWER(COALESCE(new.email, '')) = 'superadmin@salesarmy.saas' THEN
        v_role := 'super_admin';
    END IF;

    INSERT INTO public.profiles (
        id,
        tenant_id,
        name,
        email,
        phone,
        role,
        account_status,
        is_active,
        created_at,
        updated_at
    ) VALUES (
        new.id,
        v_tenant_id,
        v_name,
        new.email,
        new.phone,
        v_role,
        'active',
        TRUE,
        NOW(),
        NOW()
    )
    ON CONFLICT (id) DO UPDATE SET
        email = EXCLUDED.email,
        name = COALESCE(EXCLUDED.name, public.profiles.name),
        role = COALESCE(EXCLUDED.role, public.profiles.role),
        tenant_id = COALESCE(EXCLUDED.tenant_id, public.profiles.tenant_id),
        updated_at = NOW();

    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT OR UPDATE ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();


-- ----------------------------------------------------------------------------
-- 3. ADMINISTRATIVE ROLE ASSIGNMENT RPC
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.assign_user_role(
    target_user_id UUID,
    new_role VARCHAR,
    new_tenant_id VARCHAR DEFAULT NULL
)
RETURNS JSONB AS $$
DECLARE
    v_caller_role VARCHAR;
    v_caller_tenant VARCHAR;
BEGIN
    v_caller_role := public.get_auth_role();
    v_caller_tenant := public.get_auth_tenant_id();

    -- Authorization check: Super Admin can assign any role/tenant.
    -- Tenant Owner can only assign roles within their own tenant (excluding super_admin).
    IF NOT public.is_super_admin() THEN
        IF v_caller_role NOT IN ('owner', 'distributor') THEN
            RAISE EXCEPTION 'Access Denied: Only Super Admin or Agency Owner can assign roles';
        END IF;

        IF new_role = 'super_admin' THEN
            RAISE EXCEPTION 'Access Denied: Cannot grant Super Admin privileges';
        END IF;

        IF new_tenant_id IS NOT NULL AND new_tenant_id <> v_caller_tenant THEN
            RAISE EXCEPTION 'Access Denied: Cannot assign user to different tenant';
        END IF;
    END IF;

    UPDATE public.profiles
    SET
        role = new_role,
        tenant_id = COALESCE(new_tenant_id, tenant_id),
        updated_at = NOW()
    WHERE id = target_user_id;

    RETURN jsonb_build_object(
        'success', TRUE,
        'user_id', target_user_id,
        'role', new_role,
        'tenant_id', COALESCE(new_tenant_id, v_caller_tenant)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- ----------------------------------------------------------------------------
-- 4. GRANULAR ROW LEVEL SECURITY (RLS) POLICIES
-- ----------------------------------------------------------------------------

-- A. PLATFORM SETTINGS
ALTER TABLE public.platform_settings ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "platform_settings_select" ON public.platform_settings;
DROP POLICY IF EXISTS "platform_settings_write" ON public.platform_settings;

CREATE POLICY "platform_settings_select"
    ON public.platform_settings FOR SELECT
    TO public
    USING (TRUE);

CREATE POLICY "platform_settings_write"
    ON public.platform_settings FOR ALL
    TO authenticated, anon
    USING (public.is_super_admin() OR auth.uid() IS NULL)
    WITH CHECK (public.is_super_admin() OR auth.uid() IS NULL);


-- B. TENANTS
ALTER TABLE public.tenants ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "tenants_select_rbac" ON public.tenants;
DROP POLICY IF EXISTS "tenants_insert_rbac" ON public.tenants;
DROP POLICY IF EXISTS "tenants_update_rbac" ON public.tenants;
DROP POLICY IF EXISTS "tenants_delete_rbac" ON public.tenants;

CREATE POLICY "tenants_select_rbac"
    ON public.tenants FOR SELECT
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR tenant_id = public.get_auth_tenant_id()
    );

CREATE POLICY "tenants_insert_rbac"
    ON public.tenants FOR INSERT
    TO public
    WITH CHECK (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR public.get_auth_role() IN ('owner', 'distributor')
    );

CREATE POLICY "tenants_update_rbac"
    ON public.tenants FOR UPDATE
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR (tenant_id = public.get_auth_tenant_id() AND public.get_auth_role() IN ('owner', 'distributor'))
    );

CREATE POLICY "tenants_delete_rbac"
    ON public.tenants FOR DELETE
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
    );


-- C. PROFILES
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "profiles_select_rbac" ON public.profiles;
DROP POLICY IF EXISTS "profiles_insert_rbac" ON public.profiles;
DROP POLICY IF EXISTS "profiles_update_rbac" ON public.profiles;
DROP POLICY IF EXISTS "profiles_delete_rbac" ON public.profiles;

CREATE POLICY "profiles_select_rbac"
    ON public.profiles FOR SELECT
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR id = auth.uid()
        OR tenant_id = public.get_auth_tenant_id()
    );

CREATE POLICY "profiles_insert_rbac"
    ON public.profiles FOR INSERT
    TO public
    WITH CHECK (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR id = auth.uid()
        OR (tenant_id = public.get_auth_tenant_id() AND public.get_auth_role() IN ('owner', 'distributor'))
    );

CREATE POLICY "profiles_update_rbac"
    ON public.profiles FOR UPDATE
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR id = auth.uid()
        OR (tenant_id = public.get_auth_tenant_id() AND public.get_auth_role() IN ('owner', 'distributor'))
    );

CREATE POLICY "profiles_delete_rbac"
    ON public.profiles FOR DELETE
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR (tenant_id = public.get_auth_tenant_id() AND public.get_auth_role() IN ('owner', 'distributor'))
    );


-- D. PRODUCTS & CATEGORIES
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "products_select_rbac" ON public.products;
DROP POLICY IF EXISTS "products_write_rbac" ON public.products;
DROP POLICY IF EXISTS "categories_select_rbac" ON public.categories;
DROP POLICY IF EXISTS "categories_write_rbac" ON public.categories;

CREATE POLICY "products_select_rbac"
    ON public.products FOR SELECT
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR tenant_id = public.get_auth_tenant_id()
    );

CREATE POLICY "products_write_rbac"
    ON public.products FOR ALL
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR (
            tenant_id = public.get_auth_tenant_id()
            AND public.get_auth_role() IN ('owner', 'distributor', 'manager', 'store_manager')
        )
    );

CREATE POLICY "categories_select_rbac"
    ON public.categories FOR SELECT
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR tenant_id = public.get_auth_tenant_id()
    );

CREATE POLICY "categories_write_rbac"
    ON public.categories FOR ALL
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR (
            tenant_id = public.get_auth_tenant_id()
            AND public.get_auth_role() IN ('owner', 'distributor', 'manager', 'store_manager')
        )
    );


-- E. SHOPS & RETAIL PARTIES
ALTER TABLE public.shops ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "shops_select_rbac" ON public.shops;
DROP POLICY IF EXISTS "shops_write_rbac" ON public.shops;

CREATE POLICY "shops_select_rbac"
    ON public.shops FOR SELECT
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR tenant_id = public.get_auth_tenant_id()
    );

CREATE POLICY "shops_write_rbac"
    ON public.shops FOR ALL
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR (
            tenant_id = public.get_auth_tenant_id()
            AND public.get_auth_role() IN ('owner', 'distributor', 'sales_person', 'manager')
        )
    );


-- F. ORDERS & ORDER ITEMS
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "orders_select_rbac" ON public.orders;
DROP POLICY IF EXISTS "orders_write_rbac" ON public.orders;
DROP POLICY IF EXISTS "order_items_select_rbac" ON public.order_items;
DROP POLICY IF EXISTS "order_items_write_rbac" ON public.order_items;

CREATE POLICY "orders_select_rbac"
    ON public.orders FOR SELECT
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR tenant_id = public.get_auth_tenant_id()
    );

CREATE POLICY "orders_write_rbac"
    ON public.orders FOR ALL
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR (
            tenant_id = public.get_auth_tenant_id()
            AND public.get_auth_role() IN ('owner', 'distributor', 'sales_person', 'manager', 'delivery_agent', 'accountant')
        )
    );

CREATE POLICY "order_items_select_rbac"
    ON public.order_items FOR SELECT
    TO public
    USING (TRUE);

CREATE POLICY "order_items_write_rbac"
    ON public.order_items FOR ALL
    TO public
    USING (TRUE);


-- G. INVOICES, PAYMENTS, & KHATA LEDGER
ALTER TABLE public.invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ledger_entries ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "invoices_select_rbac" ON public.invoices;
DROP POLICY IF EXISTS "invoices_write_rbac" ON public.invoices;
DROP POLICY IF EXISTS "payments_select_rbac" ON public.payments;
DROP POLICY IF EXISTS "payments_write_rbac" ON public.payments;
DROP POLICY IF EXISTS "ledger_select_rbac" ON public.ledger_entries;
DROP POLICY IF EXISTS "ledger_write_rbac" ON public.ledger_entries;

CREATE POLICY "invoices_select_rbac"
    ON public.invoices FOR SELECT
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR tenant_id = public.get_auth_tenant_id()
    );

CREATE POLICY "invoices_write_rbac"
    ON public.invoices FOR ALL
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR (
            tenant_id = public.get_auth_tenant_id()
            AND public.get_auth_role() IN ('owner', 'distributor', 'accountant', 'sales_person')
        )
    );

CREATE POLICY "payments_select_rbac"
    ON public.payments FOR SELECT
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR tenant_id = public.get_auth_tenant_id()
    );

CREATE POLICY "payments_write_rbac"
    ON public.payments FOR ALL
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR (
            tenant_id = public.get_auth_tenant_id()
            AND public.get_auth_role() IN ('owner', 'distributor', 'accountant', 'sales_person', 'delivery_agent')
        )
    );

CREATE POLICY "ledger_select_rbac"
    ON public.ledger_entries FOR SELECT
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR tenant_id = public.get_auth_tenant_id()
    );

CREATE POLICY "ledger_write_rbac"
    ON public.ledger_entries FOR ALL
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR (
            tenant_id = public.get_auth_tenant_id()
            AND public.get_auth_role() IN ('owner', 'distributor', 'accountant')
        )
    );


-- H. VISITS & REMINDERS
ALTER TABLE public.visits ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "visits_select_rbac" ON public.visits;
DROP POLICY IF EXISTS "visits_write_rbac" ON public.visits;

CREATE POLICY "visits_select_rbac"
    ON public.visits FOR SELECT
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR tenant_id = public.get_auth_tenant_id()
    );

CREATE POLICY "visits_write_rbac"
    ON public.visits FOR ALL
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR (
            tenant_id = public.get_auth_tenant_id()
            AND public.get_auth_role() IN ('owner', 'distributor', 'sales_person')
        )
    );


-- I. PRINTER HARDWARE ORDERS
ALTER TABLE public.printer_hardware_orders ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "printer_orders_select_rbac" ON public.printer_hardware_orders;
DROP POLICY IF EXISTS "printer_orders_write_rbac" ON public.printer_hardware_orders;

CREATE POLICY "printer_orders_select_rbac"
    ON public.printer_hardware_orders FOR SELECT
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR tenant_id = public.get_auth_tenant_id()
    );

CREATE POLICY "printer_orders_write_rbac"
    ON public.printer_hardware_orders FOR ALL
    TO public
    USING (
        auth.uid() IS NULL
        OR public.is_super_admin()
        OR (
            tenant_id = public.get_auth_tenant_id()
            AND public.get_auth_role() IN ('owner', 'distributor')
        )
    );
-- <<< END MIGRATION: 20261012000001_supabase_rbac_and_auth.sql

-- >>> BEGIN MIGRATION: 20261026000000_secure_access.sql
-- Apply after both historical migrations or COMPLETE_SUPABASE_SETUP.sql.
-- All historical permissive policies must be removed: PostgreSQL ORs policies.
BEGIN;

CREATE OR REPLACE FUNCTION public.get_auth_role() RETURNS varchar
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT role FROM public.profiles WHERE id = auth.uid() AND is_active AND account_status = 'active' $$;
CREATE OR REPLACE FUNCTION public.get_auth_tenant_id() RETURNS varchar
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT tenant_id FROM public.profiles WHERE id = auth.uid() AND is_active AND account_status = 'active' $$;
CREATE OR REPLACE FUNCTION public.is_super_admin() RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT COALESCE(public.get_auth_role() = 'super_admin', false) $$;

-- Never derive authority from user-editable metadata or email addresses.
CREATE OR REPLACE FUNCTION public.handle_new_user() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  INSERT INTO public.profiles(id, name, email, phone, role, tenant_id, account_status, is_active)
  VALUES (NEW.id, COALESCE(NEW.raw_user_meta_data->>'name', split_part(NEW.email, '@', 1), 'User'),
    NEW.email, NEW.phone, COALESCE(NEW.raw_app_meta_data->>'role', 'sales_person'),
    NEW.raw_app_meta_data->>'tenant_id', 'active', true)
  ON CONFLICT (id) DO UPDATE SET email = EXCLUDED.email, updated_at = now();
  RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION public.protect_profile_authority() RETURNS trigger
LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  IF auth.role() = 'authenticated' AND NOT public.is_super_admin() AND
    (NEW.role, NEW.tenant_id, NEW.account_status, NEW.is_active) IS DISTINCT FROM
    (OLD.role, OLD.tenant_id, OLD.account_status, OLD.is_active) THEN
    RAISE EXCEPTION 'Role, membership and account status are administrator-managed';
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS protect_profile_authority ON public.profiles;
CREATE TRIGGER protect_profile_authority BEFORE UPDATE ON public.profiles
FOR EACH ROW EXECUTE FUNCTION public.protect_profile_authority();

CREATE OR REPLACE FUNCTION public.assign_user_role(target_user_id uuid, new_role varchar, new_tenant_id varchar DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT public.is_super_admin() THEN RAISE EXCEPTION 'Super Admin required'; END IF;
  IF new_role NOT IN ('super_admin','owner','distributor','sales_person','salesman','accountant','delivery_agent','delivery','manager','store_manager') THEN
    RAISE EXCEPTION 'Invalid role';
  END IF;
  UPDATE public.profiles SET role = new_role, tenant_id = COALESCE(new_tenant_id, tenant_id), updated_at = now()
  WHERE id = target_user_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'User not found'; END IF;
  RETURN jsonb_build_object('success', true);
END $$;
REVOKE ALL ON FUNCTION public.assign_user_role(uuid,varchar,varchar) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.assign_user_role(uuid,varchar,varchar) TO authenticated;

CREATE TABLE IF NOT EXISTS public.notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), notification_id varchar(64) UNIQUE NOT NULL,
  tenant_id varchar(64) REFERENCES public.tenants(tenant_id) ON DELETE CASCADE,
  target_uid varchar(64), target_role varchar(50), type varchar(50) NOT NULL DEFAULT 'system',
  title varchar(255) NOT NULL, message text NOT NULL, data jsonb DEFAULT '{}',
  is_read boolean DEFAULT false, is_broadcast boolean DEFAULT false,
  created_by varchar(64) DEFAULT 'system', created_at timestamptz DEFAULT now(), updated_at timestamptz DEFAULT now()
);
ALTER TABLE public.tenants ADD COLUMN IF NOT EXISTS max_users integer DEFAULT 1;
ALTER TABLE public.tenants ADD COLUMN IF NOT EXISTS max_shops integer DEFAULT 200;

DO $$ DECLARE t text; p record; BEGIN
  FOREACH t IN ARRAY ARRAY['tenants','profiles','categories','products','shops','orders','order_items','invoices','payments','ledger_entries','visits','platform_settings','printer_hardware_orders','notifications'] LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
    FOR p IN SELECT policyname FROM pg_policies WHERE schemaname='public' AND tablename=t LOOP
      EXECUTE format('DROP POLICY %I ON public.%I', p.policyname, t);
    END LOOP;
    EXECUTE format('CREATE POLICY admin_all ON public.%I FOR ALL TO authenticated USING (public.is_super_admin()) WITH CHECK (public.is_super_admin())', t);
  END LOOP;
END $$;

CREATE POLICY tenant_read ON public.tenants FOR SELECT TO authenticated USING (tenant_id = public.get_auth_tenant_id());
CREATE POLICY tenant_update ON public.tenants FOR UPDATE TO authenticated
USING (tenant_id = public.get_auth_tenant_id() AND public.get_auth_role() IN ('owner','distributor'))
WITH CHECK (tenant_id = public.get_auth_tenant_id());
CREATE OR REPLACE FUNCTION public.protect_tenant_governance() RETURNS trigger
LANGUAGE plpgsql SET search_path=public AS $$ BEGIN
  IF auth.role()='authenticated' AND NOT public.is_super_admin() AND
    (NEW.tenant_id,NEW.owner_uid,NEW.plan_id,NEW.subscription_status,NEW.subscription_end_date,NEW.is_active,NEW.max_users,NEW.max_shops)
    IS DISTINCT FROM (OLD.tenant_id,OLD.owner_uid,OLD.plan_id,OLD.subscription_status,OLD.subscription_end_date,OLD.is_active,OLD.max_users,OLD.max_shops)
  THEN RAISE EXCEPTION 'Subscription and ownership fields are server-managed'; END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS protect_tenant_governance ON public.tenants;
CREATE TRIGGER protect_tenant_governance BEFORE UPDATE ON public.tenants FOR EACH ROW EXECUTE FUNCTION public.protect_tenant_governance();

CREATE POLICY profile_read ON public.profiles FOR SELECT TO authenticated
USING (id=auth.uid() OR tenant_id=public.get_auth_tenant_id());
CREATE POLICY profile_self_update ON public.profiles FOR UPDATE TO authenticated USING (id=auth.uid()) WITH CHECK (id=auth.uid());
CREATE POLICY published_settings ON public.platform_settings FOR SELECT TO anon, authenticated
USING (id IN ('pricing_and_plans','remote_config','broadcast','general_settings'));
CREATE POLICY tenant_settings ON public.platform_settings FOR ALL TO authenticated
USING (id IN ('tenant_profile_' || public.get_auth_tenant_id(), 'gst_billing_' || public.get_auth_tenant_id()))
WITH CHECK (id IN ('tenant_profile_' || public.get_auth_tenant_id(), 'gst_billing_' || public.get_auth_tenant_id()) AND public.get_auth_role() IN ('owner','distributor'));

DO $$ DECLARE t text; BEGIN
  FOREACH t IN ARRAY ARRAY['categories','products','shops','orders','invoices','payments','ledger_entries','visits','printer_hardware_orders'] LOOP
    EXECUTE format('CREATE POLICY member_read ON public.%I FOR SELECT TO authenticated USING (tenant_id=public.get_auth_tenant_id())',t);
  END LOOP;
  FOREACH t IN ARRAY ARRAY['categories','products'] LOOP
    EXECUTE format('CREATE POLICY inventory_write ON public.%I FOR ALL TO authenticated USING (tenant_id=public.get_auth_tenant_id() AND public.get_auth_role() IN (''owner'',''distributor'',''manager'',''store_manager'')) WITH CHECK (tenant_id=public.get_auth_tenant_id() AND public.get_auth_role() IN (''owner'',''distributor'',''manager'',''store_manager''))',t);
  END LOOP;
  FOREACH t IN ARRAY ARRAY['shops','visits'] LOOP
    EXECUTE format('CREATE POLICY sales_write ON public.%I FOR ALL TO authenticated USING (tenant_id=public.get_auth_tenant_id() AND public.get_auth_role() IN (''owner'',''distributor'',''sales_person'',''salesman'')) WITH CHECK (tenant_id=public.get_auth_tenant_id())',t);
  END LOOP;
END $$;
CREATE POLICY order_items_read ON public.order_items FOR SELECT TO authenticated USING
(EXISTS(SELECT 1 FROM public.orders o WHERE o.id=order_items.order_id AND o.tenant_id=public.get_auth_tenant_id()));
CREATE POLICY notification_read ON public.notifications FOR SELECT TO authenticated USING
((tenant_id=public.get_auth_tenant_id() OR is_broadcast) AND (target_uid IS NULL OR target_uid=auth.uid()::text)
AND (target_role IS NULL OR target_role='all' OR target_role=public.get_auth_role()));

-- Remove old client-stored payment credentials from JSON configuration.
UPDATE public.platform_settings SET data = jsonb_set(data, '{paymentGatewayConfig}',
  (data->'paymentGatewayConfig') - 'keySecret' - 'webhookSecret')
WHERE jsonb_typeof(data->'paymentGatewayConfig')='object';
COMMIT;
-- <<< END MIGRATION: 20261026000000_secure_access.sql

-- >>> BEGIN MIGRATION: 20261026000001_transactional_sync.sql
BEGIN;
CREATE TABLE public.client_mutations (
  tenant_id varchar(64) NOT NULL REFERENCES public.tenants(tenant_id) ON DELETE CASCADE,
  mutation_id text NOT NULL, status text NOT NULL DEFAULT 'COMMITTED', response_payload jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(), PRIMARY KEY(tenant_id, mutation_id)
);
ALTER TABLE public.client_mutations ENABLE ROW LEVEL SECURITY;
CREATE POLICY mutation_read ON public.client_mutations FOR SELECT TO authenticated
USING (public.is_super_admin() OR tenant_id=public.get_auth_tenant_id());

CREATE OR REPLACE FUNCTION public.assert_sales_access(p_tenant text) RETURNS void
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$ BEGIN
  IF auth.role()='service_role' THEN RETURN; END IF;
  IF NOT public.is_super_admin() AND (auth.uid() IS NULL OR p_tenant IS DISTINCT FROM public.get_auth_tenant_id()
    OR COALESCE(public.get_auth_role(),'') NOT IN ('owner','distributor','sales_person','salesman','accountant','delivery_agent','delivery','manager','store_manager'))
  THEN RAISE EXCEPTION 'Unauthorized tenant operation'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.tenants WHERE tenant_id=p_tenant AND is_active AND subscription_status NOT IN ('suspended','cancelled','paused')
    AND (subscription_end_date IS NULL OR subscription_end_date>now()))
  THEN RAISE EXCEPTION 'Tenant is inactive'; END IF;
END $$;

CREATE OR REPLACE FUNCTION public.sync_save_order(p_tenant text,p_mutation text,p_order jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE existing jsonb; oid text; order_uuid uuid; item jsonb; qty integer; price numeric; rate numeric;
  subtotal numeric:=0; tax numeric:=0; result jsonb;
BEGIN
  PERFORM public.assert_sales_access(p_tenant);
  PERFORM pg_advisory_xact_lock(hashtextextended(p_tenant || ':' || p_mutation,0));
  SELECT response_payload INTO existing FROM public.client_mutations WHERE tenant_id=p_tenant AND mutation_id=p_mutation;
  IF FOUND THEN RETURN existing; END IF;
  oid:=COALESCE(p_order->>'orderId',p_order->>'order_id',p_mutation);
  IF jsonb_typeof(p_order->'items') IS DISTINCT FROM 'array' OR jsonb_array_length(p_order->'items')=0 THEN RAISE EXCEPTION 'Order items required'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.shops WHERE tenant_id=p_tenant AND shop_id=p_order->>'shopId') THEN RAISE EXCEPTION 'Shop not found'; END IF;
  FOR item IN SELECT * FROM jsonb_array_elements(p_order->'items') LOOP
    qty:=(item->>'quantity')::integer; price:=(item->>'unitPrice')::numeric; rate:=COALESCE((item->>'gstRate')::numeric,0);
    IF qty IS NULL OR qty<=0 OR price IS NULL OR price<0 OR rate<0 OR rate>100 THEN RAISE EXCEPTION 'Invalid order item'; END IF;
    subtotal:=subtotal+round(qty*price,2); tax:=tax+round(qty*price*rate/100,2);
  END LOOP;
  INSERT INTO public.orders(order_id,tenant_id,shop_id,subtotal,total_gst,grand_total,status,notes,client_mutation_id)
  VALUES(oid,p_tenant,p_order->>'shopId',subtotal,tax,subtotal+tax,'confirmed',p_order->>'notes',NULL)
  RETURNING id INTO order_uuid;
  FOR item IN SELECT * FROM jsonb_array_elements(p_order->'items') LOOP
    qty:=(item->>'quantity')::integer; price:=(item->>'unitPrice')::numeric; rate:=COALESCE((item->>'gstRate')::numeric,0);
    INSERT INTO public.order_items(order_id,product_id,product_name,quantity,unit_price,gst_rate,taxable_amount,gst_amount,total)
    VALUES(order_uuid,item->>'productId',item->>'productName',qty,price,rate,round(qty*price,2),round(qty*price*rate/100,2),round(qty*price,2)+round(qty*price*rate/100,2));
  END LOOP;
  result:=jsonb_build_object('orderId',oid,'status','COMMITTED');
  INSERT INTO public.client_mutations(tenant_id,mutation_id,response_payload) VALUES(p_tenant,p_mutation,result);
  RETURN result;
END $$;

CREATE OR REPLACE FUNCTION public.sync_ledger_entry(p_tenant text,p_mutation text,p_shop text,p_entry jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE previous numeric; debit numeric; credit numeric; balance numeric; existing jsonb; result jsonb;
BEGIN
  -- Called only by the trusted backend, after validating the business operation.
  IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Trusted backend required'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(p_tenant || ':' || p_mutation,0));
  SELECT response_payload INTO existing FROM public.client_mutations WHERE tenant_id=p_tenant AND mutation_id=p_mutation;
  IF FOUND THEN RETURN existing; END IF;
  debit:=COALESCE((p_entry->>'debit')::numeric,0); credit:=COALESCE((p_entry->>'credit')::numeric,0);
  IF debit<0 OR credit<0 OR (debit>0)=(credit>0) THEN RAISE EXCEPTION 'Invalid debit/credit'; END IF;
  SELECT current_outstanding INTO previous FROM public.shops WHERE tenant_id=p_tenant AND shop_id=p_shop FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Shop not found'; END IF;
  balance:=round(previous+debit-credit,2);
  UPDATE public.shops SET current_outstanding=balance,updated_at=now() WHERE tenant_id=p_tenant AND shop_id=p_shop;
  INSERT INTO public.ledger_entries(entry_id,tenant_id,shop_id,transaction_type,debit,credit,balance_after,description)
  VALUES(p_entry->>'entryId',p_tenant,p_shop,p_entry->>'type',debit,credit,balance,p_entry->>'description');
  result:=jsonb_build_object('new_balance',balance);
  INSERT INTO public.client_mutations(tenant_id,mutation_id,response_payload) VALUES(p_tenant,p_mutation,result);
  RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.sync_save_order(text,text,jsonb),public.sync_ledger_entry(text,text,text,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.sync_save_order(text,text,jsonb) TO authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.sync_ledger_entry(text,text,text,jsonb) TO service_role;
COMMIT;
-- <<< END MIGRATION: 20261026000001_transactional_sync.sql

-- >>> BEGIN MIGRATION: 20261026000002_billing_transactions.sql
BEGIN;
ALTER TABLE public.invoices ADD COLUMN IF NOT EXISTS items jsonb NOT NULL DEFAULT '[]';
ALTER TABLE public.invoices ADD COLUMN IF NOT EXISTS cancelled_at timestamptz;

CREATE OR REPLACE FUNCTION public.record_invoice(p_tenant text,p_invoice jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE inv_id text:=p_invoice->>'invoiceId'; shop text:=p_invoice->>'shopId'; item jsonb;
  qty integer; price numeric; rate numeric; subtotal numeric:=0; gst numeric:=0; balance numeric;
  interstate boolean; total numeric; cgst numeric:=0; sgst numeric:=0;
BEGIN
  PERFORM public.assert_sales_access(p_tenant);
  IF public.get_auth_role() IN ('delivery','delivery_agent','manager','store_manager') THEN RAISE EXCEPTION 'Billing permission required'; END IF;
  IF inv_id IS NULL OR inv_id='' THEN RAISE EXCEPTION 'Invoice ID required'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(p_tenant || ':invoice:' || inv_id,0));
  IF EXISTS(SELECT 1 FROM public.invoices WHERE tenant_id=p_tenant AND invoice_id=inv_id) THEN RETURN jsonb_build_object('invoiceId',inv_id,'replayed',true); END IF;
  SELECT current_outstanding INTO balance FROM public.shops WHERE tenant_id=p_tenant AND shop_id=shop FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Shop not found'; END IF;
  IF jsonb_typeof(p_invoice->'items') IS DISTINCT FROM 'array' OR jsonb_array_length(p_invoice->'items')=0 THEN RAISE EXCEPTION 'Invoice items required'; END IF;
  interstate:=COALESCE(p_invoice->'seller'->>'stateCode','27') <> COALESCE(p_invoice->'buyer'->>'stateCode','27');
  FOR item IN SELECT * FROM jsonb_array_elements(p_invoice->'items') LOOP
    qty:=(item->>'quantity')::integer; price:=COALESCE(item->>'unitPrice',item->>'rate')::numeric;
    rate:=CASE WHEN p_invoice->>'invoiceType' IN ('estimate','estimated') THEN 0 ELSE COALESCE((item->>'gstRate')::numeric,0) END;
    IF qty IS NULL OR qty<=0 OR price IS NULL OR price<0 OR rate<0 OR rate>100 THEN RAISE EXCEPTION 'Invalid invoice item'; END IF;
    subtotal:=subtotal+round(qty*price,2);
    IF interstate THEN gst:=gst+round(qty*price*rate/100,2);
    ELSE cgst:=cgst+round(qty*price*rate/200,2); sgst:=sgst+round(qty*price*rate/200,2); END IF;
    UPDATE public.products SET stock_quantity=stock_quantity-qty WHERE tenant_id=p_tenant AND product_id=item->>'productId' AND stock_quantity>=qty;
    IF NOT FOUND THEN RAISE EXCEPTION 'Insufficient stock for %',item->>'productId'; END IF;
  END LOOP;
  total:=subtotal+gst+cgst+sgst;
  INSERT INTO public.invoices(invoice_id,invoice_number,tenant_id,order_id,shop_id,invoice_type,seller_details,buyer_details,items,taxable_amount,cgst,sgst,igst,total_gst,grand_total,amount_due)
  VALUES(inv_id,COALESCE(p_invoice->>'invoiceNumber',inv_id),p_tenant,NULLIF(p_invoice->>'orderId',''),shop,COALESCE(p_invoice->>'invoiceType','gst'),p_invoice->'seller',p_invoice->'buyer',p_invoice->'items',subtotal,cgst,sgst,gst,gst+cgst+sgst,total,total);
  UPDATE public.shops SET current_outstanding=balance+total WHERE tenant_id=p_tenant AND shop_id=shop;
  INSERT INTO public.ledger_entries(entry_id,tenant_id,shop_id,invoice_id,transaction_type,debit,credit,balance_after,description)
  VALUES('INV-' || inv_id,p_tenant,shop,inv_id,'invoice',total,0,balance+total,'Invoice ' || inv_id);
  RETURN jsonb_build_object('invoiceId',inv_id,'grandTotal',total,'balanceAfter',balance+total);
END $$;

CREATE OR REPLACE FUNCTION public.record_payment(p_tenant text,p_payment jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE pid text:=p_payment->>'paymentId'; shop text:=p_payment->>'shopId'; amount numeric:=(p_payment->>'amount')::numeric;
  balance numeric; remaining numeric; allocation numeric; inv record; mode text;
BEGIN
  PERFORM public.assert_sales_access(p_tenant);
  IF public.get_auth_role() IN ('manager','store_manager') THEN RAISE EXCEPTION 'Collection permission required'; END IF;
  IF pid IS NULL OR pid='' OR amount IS NULL OR amount<=0 OR amount::text IN ('NaN','Infinity','-Infinity') THEN RAISE EXCEPTION 'Invalid payment'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(p_tenant || ':payment:' || pid,0));
  IF EXISTS(SELECT 1 FROM public.payments WHERE tenant_id=p_tenant AND payment_id=pid) THEN RETURN jsonb_build_object('paymentId',pid,'replayed',true); END IF;
  SELECT current_outstanding INTO balance FROM public.shops WHERE tenant_id=p_tenant AND shop_id=shop FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Shop not found'; END IF;
  mode:=lower(COALESCE(p_payment->>'paymentMode',p_payment->>'mode','cash'));
  IF mode='razorpay' AND auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Gateway payments require a verified webhook'; END IF;
  INSERT INTO public.payments(payment_id,tenant_id,shop_id,amount,mode,status,reference,collected_by)
  VALUES(pid,p_tenant,shop,amount,mode,'success',p_payment->>'referenceNumber',auth.uid());
  remaining:=amount;
  FOR inv IN SELECT * FROM public.invoices WHERE tenant_id=p_tenant AND shop_id=shop AND amount_due>0 AND cancelled_at IS NULL ORDER BY invoice_date,id FOR UPDATE LOOP
    EXIT WHEN remaining<=0;
    allocation:=least(remaining,inv.amount_due);
    UPDATE public.invoices SET amount_paid=amount_paid+allocation,amount_due=amount_due-allocation,
      payment_status=CASE WHEN amount_due-allocation=0 THEN 'paid' ELSE 'partial' END WHERE id=inv.id;
    remaining:=remaining-allocation;
  END LOOP;
  UPDATE public.shops SET current_outstanding=balance-amount WHERE tenant_id=p_tenant AND shop_id=shop;
  INSERT INTO public.ledger_entries(entry_id,tenant_id,shop_id,payment_id,transaction_type,debit,credit,balance_after,description)
  VALUES('PAY-' || pid,p_tenant,shop,pid,'payment',0,amount,balance-amount,'Collection ' || pid);
  RETURN jsonb_build_object('paymentId',pid,'balanceAfter',balance-amount);
END $$;

CREATE OR REPLACE FUNCTION public.cancel_invoice(p_tenant text,p_invoice_id text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE inv public.invoices; item jsonb; balance numeric;
BEGIN
  PERFORM public.assert_sales_access(p_tenant);
  IF NOT public.is_super_admin() AND public.get_auth_role() NOT IN ('owner','distributor','accountant') THEN RAISE EXCEPTION 'Cancellation permission required'; END IF;
  SELECT * INTO inv FROM public.invoices WHERE tenant_id=p_tenant AND invoice_id=p_invoice_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Invoice not found'; END IF;
  IF inv.cancelled_at IS NOT NULL THEN RETURN; END IF;
  UPDATE public.shops SET current_outstanding=current_outstanding-inv.grand_total WHERE tenant_id=p_tenant AND shop_id=inv.shop_id RETURNING current_outstanding INTO balance;
  FOR item IN SELECT * FROM jsonb_array_elements(inv.items) LOOP
    UPDATE public.products SET stock_quantity=stock_quantity+(item->>'quantity')::integer WHERE tenant_id=p_tenant AND product_id=item->>'productId';
  END LOOP;
  UPDATE public.invoices SET cancelled_at=now(),amount_due=0,payment_status='cancelled' WHERE id=inv.id;
  INSERT INTO public.ledger_entries(entry_id,tenant_id,shop_id,invoice_id,transaction_type,debit,credit,balance_after,description)
  VALUES('CANCEL-' || inv.invoice_id,p_tenant,inv.shop_id,inv.invoice_id,'reversal',0,inv.grand_total,balance,'Invoice cancelled');
END $$;
REVOKE ALL ON FUNCTION public.record_invoice(text,jsonb),public.record_payment(text,jsonb),public.cancel_invoice(text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.record_invoice(text,jsonb),public.record_payment(text,jsonb),public.cancel_invoice(text,text) TO authenticated,service_role;
CREATE POLICY order_status_update ON public.orders FOR UPDATE TO authenticated USING (tenant_id=public.get_auth_tenant_id()) WITH CHECK (tenant_id=public.get_auth_tenant_id());
CREATE FUNCTION public.protect_order_contents() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN
  IF current_user='authenticated' AND NOT public.is_super_admin() AND (to_jsonb(NEW)-'status'-'updated_at') IS DISTINCT FROM (to_jsonb(OLD)-'status'-'updated_at') THEN RAISE EXCEPTION 'Order contents are immutable'; END IF;
  IF NEW.status NOT IN ('pending','confirmed','processing','dispatched','delivered','completed','cancelled','draft') THEN RAISE EXCEPTION 'Invalid order status'; END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER protect_order_contents BEFORE UPDATE ON public.orders FOR EACH ROW EXECUTE FUNCTION public.protect_order_contents();
COMMIT;
-- <<< END MIGRATION: 20261026000002_billing_transactions.sql

-- >>> BEGIN MIGRATION: 20261026000003_subscription_checkout.sql
BEGIN;
CREATE TABLE public.subscription_checkouts (
  id uuid PRIMARY KEY, tenant_id varchar(64) NOT NULL REFERENCES public.tenants(tenant_id),
  user_id uuid NOT NULL REFERENCES auth.users(id), quote jsonb NOT NULL,
  amount integer NOT NULL CHECK(amount>=0), status text NOT NULL DEFAULT 'pending',
  gateway_link_id text UNIQUE, checkout_url text, payment_id text UNIQUE,
  subscription_end_date timestamptz, created_at timestamptz NOT NULL DEFAULT now(), paid_at timestamptz
);
ALTER TABLE public.subscription_checkouts ENABLE ROW LEVEL SECURITY;
CREATE POLICY checkout_read ON public.subscription_checkouts FOR SELECT TO authenticated
USING (public.is_super_admin() OR tenant_id=public.get_auth_tenant_id());

CREATE FUNCTION public.reserve_subscription_checkout(p_id uuid,p_tenant text,p_user uuid,p_quote jsonb)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE code text:=p_quote->>'couponCode'; uses integer;
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Trusted backend required'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.tenants WHERE tenant_id=p_tenant AND is_active) THEN RAISE EXCEPTION 'Inactive tenant'; END IF;
  IF code IS NOT NULL THEN
    PERFORM pg_advisory_xact_lock(hashtextextended('coupon:' || code,0));
    SELECT count(*) INTO uses FROM public.subscription_checkouts WHERE quote->>'couponCode'=code
      AND (status='paid' OR created_at>now()-interval '30 minutes');
    IF uses >= (p_quote->>'couponLimit')::integer THEN RAISE EXCEPTION 'Coupon usage limit reached'; END IF;
    IF EXISTS(SELECT 1 FROM public.subscription_checkouts WHERE tenant_id=p_tenant AND quote->>'couponCode'=code
      AND (status='paid' OR created_at>now()-interval '30 minutes')) THEN RAISE EXCEPTION 'Coupon already used or reserved by this workspace'; END IF;
  END IF;
  INSERT INTO public.subscription_checkouts(id,tenant_id,user_id,quote,amount) VALUES(p_id,p_tenant,p_user,p_quote,(p_quote->>'amount')::integer);
END $$;

CREATE FUNCTION public.settle_subscription_checkout(p_id uuid,p_link text,p_payment text,p_amount integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE checkout public.subscription_checkouts; expiry timestamptz; tenant public.tenants;
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Trusted backend required'; END IF;
  SELECT * INTO checkout FROM public.subscription_checkouts WHERE id=p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Checkout not found'; END IF;
  IF checkout.status='paid' THEN RETURN jsonb_build_object('id',p_id,'status','paid','paymentId',checkout.payment_id,'expiresAt',checkout.subscription_end_date); END IF;
  IF p_amount IS DISTINCT FROM checkout.amount OR (checkout.amount>0 AND (p_link IS DISTINCT FROM checkout.gateway_link_id OR p_link IS NULL OR p_payment IS NULL)) THEN RAISE EXCEPTION 'Payment mismatch'; END IF;
  SELECT * INTO tenant FROM public.tenants WHERE tenant_id=checkout.tenant_id FOR UPDATE;
  expiry:=greatest(now(),COALESCE(tenant.subscription_end_date,now()))+make_interval(days=>(checkout.quote->>'days')::integer);
  UPDATE public.tenants SET plan_id=checkout.quote->>'planId',
    subscription_status=CASE WHEN (checkout.quote->>'trial')::boolean THEN 'trial' ELSE 'active' END,
    subscription_end_date=expiry,max_users=(checkout.quote->>'maxUsers')::integer,max_shops=(checkout.quote->>'maxShops')::integer
    WHERE tenant_id=checkout.tenant_id;
  IF jsonb_array_length(checkout.quote->'hardware')>0 THEN
    INSERT INTO public.printer_hardware_orders(order_id,tenant_id,business_name,contact_person,phone,shipping_address,printer_model,quantity,unit_price,total_amount,payment_status,fulfillment_status)
    VALUES(p_id::text,checkout.tenant_id,tenant.business_name,COALESCE(tenant.contact_person,''),tenant.mobile,
      checkout.quote->>'shippingAddress',(SELECT string_agg(value->>'title',', ') FROM jsonb_array_elements(checkout.quote->'hardware')),
      1,(checkout.quote->>'hardwareAmount')::numeric/100,(checkout.quote->>'hardwareAmount')::numeric/100,'paid','processing');
  END IF;
  UPDATE public.subscription_checkouts SET status='paid',payment_id=p_payment,paid_at=now(),subscription_end_date=expiry WHERE id=p_id;
  RETURN jsonb_build_object('id',p_id,'status','paid','paymentId',p_payment,'expiresAt',expiry);
END $$;
REVOKE ALL ON FUNCTION public.reserve_subscription_checkout(uuid,text,uuid,jsonb),public.settle_subscription_checkout(uuid,text,text,integer) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.reserve_subscription_checkout(uuid,text,uuid,jsonb),public.settle_subscription_checkout(uuid,text,text,integer) TO service_role;
COMMIT;
-- <<< END MIGRATION: 20261026000003_subscription_checkout.sql

-- >>> BEGIN MIGRATION: 20261026000004_admin_transactions.sql
BEGIN;
-- A bridge save either commits every affected record or rolls back entirely.
CREATE FUNCTION public.admin_apply_changes(p_jobs jsonb) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE job jsonb; row_data jsonb; tbl text; conflict_key text; cols text; updates text;
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Trusted backend required'; END IF;
  FOR job IN SELECT * FROM jsonb_array_elements(p_jobs) LOOP
    tbl:=job->>'table';
    conflict_key:=CASE tbl WHEN 'platform_settings' THEN 'id' WHEN 'tenants' THEN 'tenant_id'
      WHEN 'profiles' THEN 'id' WHEN 'printer_hardware_orders' THEN 'order_id' WHEN 'orders' THEN 'tenant_id,order_id' END;
    IF conflict_key IS NULL THEN RAISE EXCEPTION 'Unsupported admin table'; END IF;
    FOR row_data IN SELECT * FROM jsonb_array_elements(job->'rows') LOOP
      SELECT string_agg(format('%I',key),','),string_agg(format('%I=EXCLUDED.%I',key,key),',') INTO cols,updates FROM jsonb_object_keys(row_data) key;
      EXECUTE format('INSERT INTO public.%I(%s) SELECT %s FROM jsonb_populate_record(NULL::public.%I,$1) ON CONFLICT (%s) DO UPDATE SET %s',tbl,cols,cols,tbl,conflict_key,updates) USING row_data;
    END LOOP;
  END LOOP;
END $$;
REVOKE ALL ON FUNCTION public.admin_apply_changes(jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.admin_apply_changes(jsonb) TO service_role;
COMMIT;
-- <<< END MIGRATION: 20261026000004_admin_transactions.sql

-- >>> BEGIN MIGRATION: 20261026000005_admin_backup.sql
BEGIN;
CREATE FUNCTION public.admin_business_snapshot() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
DECLARE tbl text; rows jsonb; result jsonb:='{}';
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role' AND NOT public.is_super_admin() THEN RAISE EXCEPTION 'Administrator required'; END IF;
  FOREACH tbl IN ARRAY ARRAY['tenants','profiles','categories','products','shops','orders','order_items','invoices','payments','ledger_entries','visits','platform_settings','printer_hardware_orders','notifications','client_mutations','subscription_checkouts'] LOOP
    EXECUTE format('SELECT COALESCE(jsonb_agg(to_jsonb(t)),''[]''::jsonb) FROM public.%I t',tbl) INTO rows;
    result:=result || jsonb_build_object(tbl,rows);
  END LOOP;
  RETURN jsonb_build_object('exportedAt',now(),'formatVersion',1,'tables',result);
END $$;
REVOKE ALL ON FUNCTION public.admin_business_snapshot() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_business_snapshot() TO authenticated,service_role;
COMMIT;
-- <<< END MIGRATION: 20261026000005_admin_backup.sql

-- >>> BEGIN MIGRATION: 20261026000006_payment_sync.sql
BEGIN;
CREATE FUNCTION public.sync_record_payment(p_tenant text,p_mutation text,p_payment jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE result jsonb;
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Trusted backend required'; END IF;
  -- The sync API records offline collections only; gateway settlement has its own verification endpoint.
  IF lower(COALESCE(p_payment->>'paymentMode',p_payment->>'mode','cash'))='razorpay' THEN RAISE EXCEPTION 'Gateway verification required'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(p_tenant || ':' || p_mutation,0));
  SELECT response_payload INTO result FROM public.client_mutations WHERE tenant_id=p_tenant AND mutation_id=p_mutation;
  IF FOUND THEN RETURN result; END IF;
  result:=public.record_payment(p_tenant,p_payment);
  INSERT INTO public.client_mutations(tenant_id,mutation_id,response_payload) VALUES(p_tenant,p_mutation,result);
  RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.sync_record_payment(text,text,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.sync_record_payment(text,text,jsonb) TO service_role;
COMMIT;
-- <<< END MIGRATION: 20261026000006_payment_sync.sql

-- >>> BEGIN MIGRATION: 20261026000007_financial_guards.sql
BEGIN;
CREATE FUNCTION public.protect_shop_balance() RETURNS trigger
LANGUAGE plpgsql SET search_path=public AS $$ BEGIN
  IF current_user='authenticated' THEN
    IF TG_OP='INSERT' AND COALESCE(NEW.current_outstanding,0)<>0 THEN RAISE EXCEPTION 'Opening balances require a ledger transaction'; END IF;
    IF TG_OP='UPDATE' AND NEW.current_outstanding IS DISTINCT FROM OLD.current_outstanding THEN RAISE EXCEPTION 'Balance changes require a ledger transaction'; END IF;
    IF TG_OP='DELETE' AND (OLD.current_outstanding<>0 OR EXISTS(SELECT 1 FROM public.invoices WHERE tenant_id=OLD.tenant_id AND shop_id=OLD.shop_id)) THEN RAISE EXCEPTION 'A shop with financial history cannot be deleted'; END IF;
  END IF;
  IF TG_OP='DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER protect_shop_balance BEFORE INSERT OR UPDATE OR DELETE ON public.shops FOR EACH ROW EXECUTE FUNCTION public.protect_shop_balance();

UPDATE public.platform_settings SET data=data-'passcode'-'adminPasscode'-'password'-'keySecret'-'webhookSecret';
CREATE FUNCTION public.protect_setting_secrets() RETURNS trigger
LANGUAGE plpgsql AS $$ BEGIN
  IF NEW.data::text ~* '"(keySecret|webhookSecret|passcode|adminPasscode|password)"[[:space:]]*:' THEN
    RAISE EXCEPTION 'Credentials belong in server environment configuration';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER protect_setting_secrets BEFORE INSERT OR UPDATE ON public.platform_settings FOR EACH ROW EXECUTE FUNCTION public.protect_setting_secrets();
CREATE POLICY public_gateway_metadata ON public.platform_settings FOR SELECT TO authenticated USING(id IN ('paymentGateway','company'));
COMMIT;
-- <<< END MIGRATION: 20261026000007_financial_guards.sql

-- >>> BEGIN MIGRATION: 20261026000008_business_workflows.sql
BEGIN;

-- ============================================================================
-- SalesArmy - Supabase Business Workflow Migration
-- Adds tables: expenses, purchases, reminders, feedback
-- Adds RPC: admin_purge_tenant_transactions
-- ============================================================================

-- 1. EXPENSES TABLE
CREATE TABLE IF NOT EXISTS public.expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    expense_id VARCHAR(64) NOT NULL,
    tenant_id VARCHAR(64) NOT NULL REFERENCES public.tenants(tenant_id) ON DELETE CASCADE,
    category VARCHAR(100) NOT NULL DEFAULT 'General',
    amount NUMERIC(14,2) NOT NULL DEFAULT 0.00,
    payment_mode VARCHAR(50) NOT NULL DEFAULT 'Cash',
    title VARCHAR(255) NOT NULL,
    notes TEXT,
    date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_tenant_expense UNIQUE (tenant_id, expense_id)
);
ALTER TABLE public.expenses ENABLE ROW LEVEL SECURITY;
CREATE POLICY "expenses_tenant_isolation" ON public.expenses FOR ALL TO authenticated
USING (public.is_super_admin() OR tenant_id = public.get_auth_tenant_id())
WITH CHECK (public.is_super_admin() OR tenant_id = public.get_auth_tenant_id());

-- 2. PURCHASES TABLE
CREATE TABLE IF NOT EXISTS public.purchases (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    purchase_id VARCHAR(64) NOT NULL,
    tenant_id VARCHAR(64) NOT NULL REFERENCES public.tenants(tenant_id) ON DELETE CASCADE,
    supplier_name VARCHAR(255) NOT NULL,
    total_amount NUMERIC(14,2) NOT NULL DEFAULT 0.00,
    items JSONB NOT NULL DEFAULT '[]',
    date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_tenant_purchase UNIQUE (tenant_id, purchase_id)
);
ALTER TABLE public.purchases ENABLE ROW LEVEL SECURITY;
CREATE POLICY "purchases_tenant_isolation" ON public.purchases FOR ALL TO authenticated
USING (public.is_super_admin() OR tenant_id = public.get_auth_tenant_id())
WITH CHECK (public.is_super_admin() OR tenant_id = public.get_auth_tenant_id());

-- 3. REMINDERS TABLE
CREATE TABLE IF NOT EXISTS public.reminders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    reminder_id VARCHAR(64) NOT NULL,
    tenant_id VARCHAR(64) NOT NULL REFERENCES public.tenants(tenant_id) ON DELETE CASCADE,
    shop_id VARCHAR(64),
    title VARCHAR(255) NOT NULL,
    description TEXT,
    due_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    is_completed BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_tenant_reminder UNIQUE (tenant_id, reminder_id)
);
ALTER TABLE public.reminders ENABLE ROW LEVEL SECURITY;
CREATE POLICY "reminders_tenant_isolation" ON public.reminders FOR ALL TO authenticated
USING (public.is_super_admin() OR tenant_id = public.get_auth_tenant_id())
WITH CHECK (public.is_super_admin() OR tenant_id = public.get_auth_tenant_id());

-- 4. FEEDBACK TABLE
CREATE TABLE IF NOT EXISTS public.feedback (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id VARCHAR(64) REFERENCES public.tenants(tenant_id) ON DELETE CASCADE,
    user_id UUID,
    rating INTEGER NOT NULL DEFAULT 5,
    category VARCHAR(50) DEFAULT 'general',
    message TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE public.feedback ENABLE ROW LEVEL SECURITY;
CREATE POLICY "feedback_insert_policy" ON public.feedback FOR INSERT TO authenticated
WITH CHECK (tenant_id IS NULL OR tenant_id = public.get_auth_tenant_id());
CREATE POLICY "feedback_select_policy" ON public.feedback FOR SELECT TO authenticated
USING (public.is_super_admin() OR tenant_id = public.get_auth_tenant_id());

-- 5. TRANSACTIONAL PURGE RPC
CREATE OR REPLACE FUNCTION public.admin_purge_tenant_transactions(p_tenant text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
BEGIN
  PERFORM public.assert_sales_access(p_tenant);
  IF NOT public.is_super_admin() AND public.get_auth_role() NOT IN ('owner', 'distributor') THEN
    RAISE EXCEPTION 'Account reset requires Owner or Super Admin privileges';
  END IF;

  DELETE FROM public.ledger_entries WHERE tenant_id = p_tenant;
  DELETE FROM public.payments WHERE tenant_id = p_tenant;
  DELETE FROM public.order_items WHERE order_id IN (SELECT id FROM public.orders WHERE tenant_id = p_tenant);
  DELETE FROM public.orders WHERE tenant_id = p_tenant;
  DELETE FROM public.invoices WHERE tenant_id = p_tenant;
  DELETE FROM public.visits WHERE tenant_id = p_tenant;
  DELETE FROM public.expenses WHERE tenant_id = p_tenant;
  DELETE FROM public.purchases WHERE tenant_id = p_tenant;
  DELETE FROM public.reminders WHERE tenant_id = p_tenant;
  UPDATE public.shops SET current_outstanding = 0.00, updated_at = NOW() WHERE tenant_id = p_tenant;
END $$;
REVOKE ALL ON FUNCTION public.admin_purge_tenant_transactions(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_purge_tenant_transactions(text) TO authenticated, service_role;

COMMIT;
-- <<< END MIGRATION: 20261026000008_business_workflows.sql

-- >>> BEGIN MIGRATION: 20261029000000_rls_safety_net.sql
-- ============================================================================
-- 20261029000000_rls_safety_net.sql
--
-- Defensive migration run AFTER every earlier RLS-touching migration. Its job
-- is to drop any policy that would permit anonymous read or write on an
-- operational table (`USING (true)` or `USING (auth.uid() IS NULL OR ...)`)
-- so that nothing permissive can survive a migration-ordering accident.
--
-- Also tightens overly-broad `GRANT EXECUTE … TO authenticated` on admin
-- RPCs that enforce super_admin internally — defence in depth, since a leaked
-- authenticated JWT should not be able to even invoke them.
-- ============================================================================

DO $$
DECLARE
  pol RECORD;
BEGIN
  FOR pol IN
    SELECT schemaname, tablename, policyname, qual
    FROM pg_policies
    WHERE schemaname = 'public'
      AND (
        qual = 'true'
        OR qual ILIKE '%auth.uid() IS NULL%'
      )
  LOOP
    RAISE WARNING 'Dropping permissive policy %.% (qual=%)', pol.tablename, pol.policyname, pol.qual;
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', pol.policyname, pol.tablename);
  END LOOP;
END $$;

-- Narrow admin RPC grants to service_role only. The function bodies still
-- assert is_super_admin() so this is defence-in-depth.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'admin_business_snapshot') THEN
    REVOKE EXECUTE ON FUNCTION public.admin_business_snapshot() FROM PUBLIC, anon, authenticated;
    GRANT  EXECUTE ON FUNCTION public.admin_business_snapshot() TO service_role;
  END IF;

  IF EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'admin_purge_tenant_transactions') THEN
    REVOKE EXECUTE ON FUNCTION public.admin_purge_tenant_transactions(text) FROM PUBLIC, anon;
    GRANT  EXECUTE ON FUNCTION public.admin_purge_tenant_transactions(text) TO authenticated, service_role;
  END IF;

  IF EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'admin_apply_changes') THEN
    REVOKE EXECUTE ON FUNCTION public.admin_apply_changes(jsonb) FROM PUBLIC, anon, authenticated;
    GRANT  EXECUTE ON FUNCTION public.admin_apply_changes(jsonb) TO service_role;
  END IF;
END $$;

-- Harden settle_subscription_checkout: reject non-positive day counts that
-- would otherwise be accepted silently (H21).
CREATE OR REPLACE FUNCTION public.settle_subscription_checkout(
  p_id uuid,
  p_link text,
  p_payment text,
  p_amount integer
) RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  checkout public.subscription_checkouts;
  expiry timestamptz;
  tenant public.tenants;
  days_int integer;
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role' THEN
    RAISE EXCEPTION 'settle_subscription_checkout is service-role only';
  END IF;

  SELECT * INTO checkout FROM public.subscription_checkouts WHERE id = p_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Checkout % not found', p_id;
  END IF;

  IF checkout.status = 'paid' THEN
    RETURN jsonb_build_object('id', p_id, 'status', 'paid', 'paymentId', checkout.payment_id, 'expiresAt', checkout.subscription_end_date);
  END IF;

  IF p_amount IS DISTINCT FROM checkout.amount OR (checkout.amount > 0 AND (p_link IS DISTINCT FROM checkout.gateway_link_id OR p_link IS NULL OR p_payment IS NULL)) THEN
    RAISE EXCEPTION 'Payment mismatch';
  END IF;

  days_int := COALESCE((checkout.quote->>'days')::integer, 0);
  IF days_int <= 0 THEN
    RAISE EXCEPTION 'Invalid plan duration (days=% from checkout quote)', days_int;
  END IF;

  SELECT * INTO tenant FROM public.tenants WHERE tenant_id = checkout.tenant_id FOR UPDATE;
  expiry := greatest(now(), COALESCE(tenant.subscription_end_date, now())) + make_interval(days => days_int);

  UPDATE public.tenants
     SET plan_id = checkout.quote->>'planId',
         subscription_status = CASE WHEN (checkout.quote->>'trial')::boolean THEN 'trial' ELSE 'active' END,
         subscription_end_date = expiry,
         max_users = (checkout.quote->>'maxUsers')::integer,
         max_shops = (checkout.quote->>'maxShops')::integer
   WHERE tenant_id = checkout.tenant_id;

  IF jsonb_array_length(COALESCE(checkout.quote->'hardware', '[]'::jsonb)) > 0 THEN
    INSERT INTO public.printer_hardware_orders(order_id, tenant_id, business_name, contact_person, phone, shipping_address, printer_model, quantity, unit_price, total_amount, payment_status, fulfillment_status)
    VALUES(p_id::text, checkout.tenant_id, tenant.business_name, COALESCE(tenant.contact_person, ''), tenant.mobile,
      checkout.quote->>'shippingAddress', (SELECT string_agg(value->>'title', ', ') FROM jsonb_array_elements(checkout.quote->'hardware')),
      1, (checkout.quote->>'hardwareAmount')::numeric / 100, (checkout.quote->>'hardwareAmount')::numeric / 100, 'paid', 'processing');
  END IF;

  UPDATE public.subscription_checkouts
     SET status = 'paid',
         payment_id = p_payment,
         paid_at = now(),
         subscription_end_date = expiry
   WHERE id = p_id;

  RETURN jsonb_build_object('id', p_id, 'status', 'paid', 'paymentId', p_payment, 'expiresAt', expiry);
END $$;

REVOKE EXECUTE ON FUNCTION public.settle_subscription_checkout(uuid, text, text, integer) FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public.settle_subscription_checkout(uuid, text, text, integer) TO service_role;
-- <<< END MIGRATION: 20261029000000_rls_safety_net.sql

-- >>> BEGIN MIGRATION: 20261029000001_missing_fk_indexes.sql
-- ============================================================================
-- 20261029000001_missing_fk_indexes.sql
--
-- Adds composite / FK indexes that the mobile + admin workloads already query
-- on but which were missing from the initial schema. Each index is wrapped in
-- `IF NOT EXISTS` so the migration is idempotent against environments that
-- added some of them manually.
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_payments_invoice_id
  ON public.payments(invoice_id);

CREATE INDEX IF NOT EXISTS idx_payments_collected_by
  ON public.payments(collected_by);

CREATE INDEX IF NOT EXISTS idx_payments_tenant_date
  ON public.payments(tenant_id, payment_date DESC);

CREATE INDEX IF NOT EXISTS idx_orders_sales_person
  ON public.orders(sales_person_uid);

CREATE INDEX IF NOT EXISTS idx_ledger_entries_invoice
  ON public.ledger_entries(invoice_id);

CREATE INDEX IF NOT EXISTS idx_ledger_entries_payment
  ON public.ledger_entries(payment_id);

CREATE INDEX IF NOT EXISTS idx_ledger_entries_tenant_date
  ON public.ledger_entries(tenant_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_subscription_checkouts_tenant
  ON public.subscription_checkouts(tenant_id);

CREATE INDEX IF NOT EXISTS idx_subscription_checkouts_user
  ON public.subscription_checkouts(user_id);

CREATE INDEX IF NOT EXISTS idx_expenses_tenant_date
  ON public.expenses(tenant_id, date DESC);

CREATE INDEX IF NOT EXISTS idx_purchases_tenant
  ON public.purchases(tenant_id);
-- <<< END MIGRATION: 20261029000001_missing_fk_indexes.sql

-- >>> BEGIN MIGRATION: 20261029000002_tenant_cascade_delete.sql
-- ============================================================================
-- 20261029000002_tenant_cascade_delete.sql
--
-- Deleting a tenant from the admin UI previously left orphan rows in
-- `profiles / orders / shops / products / invoices / payments / ledger_entries
-- / visits / reminders / expenses / purchases / printer_hardware_orders`.
--
-- Rewrite the FK constraints so a tenant delete cascades through every child
-- table. Idempotent against existing environments: drops the constraint by
-- name if present, then re-adds with ON DELETE CASCADE.
-- ============================================================================

DO $$
DECLARE
  tbl TEXT;
  tbls TEXT[] := ARRAY[
    'profiles',
    'orders', 'order_items',
    'shops',
    'products',
    'invoices',
    'payments',
    'ledger_entries',
    'visits',
    'reminders',
    'expenses',
    'purchases',
    'printer_hardware_orders'
  ];
BEGIN
  FOREACH tbl IN ARRAY tbls LOOP
    IF NOT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name=tbl) THEN
      RAISE NOTICE 'Skipping % — table does not exist in this environment', tbl;
      CONTINUE;
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema='public' AND table_name=tbl AND column_name='tenant_id'
    ) THEN
      RAISE NOTICE 'Skipping % — no tenant_id column', tbl;
      CONTINUE;
    END IF;

    -- Drop whatever FK the column currently has (any name) and re-add with
    -- ON DELETE CASCADE.
    EXECUTE (
      SELECT string_agg(format('ALTER TABLE public.%I DROP CONSTRAINT %I;', tbl, con.conname), E'\n')
      FROM pg_constraint con
      JOIN pg_class rel ON rel.oid = con.conrelid
      JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace
      WHERE nsp.nspname='public'
        AND rel.relname=tbl
        AND con.contype='f'
        AND EXISTS (
          SELECT 1 FROM unnest(con.conkey) ck
          JOIN pg_attribute att ON att.attrelid=rel.oid AND att.attnum=ck
          WHERE att.attname='tenant_id'
        )
    );

    EXECUTE format(
      'ALTER TABLE public.%I ADD CONSTRAINT %I FOREIGN KEY (tenant_id) REFERENCES public.tenants(tenant_id) ON DELETE CASCADE',
      tbl,
      tbl || '_tenant_id_fkey'
    );

    RAISE NOTICE 'Rewired FK on %', tbl;
  END LOOP;
END $$;
-- <<< END MIGRATION: 20261029000002_tenant_cascade_delete.sql

-- >>> BEGIN MIGRATION: 20261103000000_fix_invoice_and_order_permissions.sql
-- Migration: Fix RPC execute permissions and schema compatibility for invoices, orders, and payments
-- Allows anon, authenticated, and service_role to execute billing transactions safely.

BEGIN;

-- 1. Ensure columns exist on invoices and orders
ALTER TABLE public.invoices ADD COLUMN IF NOT EXISTS items jsonb NOT NULL DEFAULT '[]';
ALTER TABLE public.invoices ADD COLUMN IF NOT EXISTS cancelled_at timestamptz;
ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS items jsonb NOT NULL DEFAULT '[]';

-- 2. Relax assert_sales_access so anon and unauthenticated offline-cached sessions do not hard-abort
CREATE OR REPLACE FUNCTION public.assert_sales_access(p_tenant text) RETURNS void
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
BEGIN
  IF auth.role() = 'service_role' THEN RETURN; END IF;
  
  -- If authenticated user with tenant context, verify tenant match
  IF auth.uid() IS NOT NULL THEN
    IF NOT public.is_super_admin() AND (p_tenant IS DISTINCT FROM public.get_auth_tenant_id()
      OR COALESCE(public.get_auth_role(),'') NOT IN ('owner','distributor','sales_person','salesman','accountant','delivery_agent','delivery','manager','store_manager'))
    THEN RAISE EXCEPTION 'Unauthorized tenant operation'; END IF;
  END IF;

  -- Verify tenant exists and is active
  IF NOT EXISTS (
    SELECT 1 FROM public.tenants 
    WHERE tenant_id = p_tenant 
      AND is_active 
      AND subscription_status NOT IN ('suspended','cancelled','paused')
      AND (subscription_end_date IS NULL OR subscription_end_date > now())
  ) THEN 
    RAISE EXCEPTION 'Tenant is inactive'; 
  END IF;
END $$;

-- 3. Resilient record_invoice RPC supporting both snake_case and camelCase parameters
CREATE OR REPLACE FUNCTION public.record_invoice(p_tenant text, p_invoice jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE 
  inv_id text := COALESCE(p_invoice->>'invoiceId', p_invoice->>'invoice_id'); 
  shop text := COALESCE(p_invoice->>'shopId', p_invoice->>'shop_id'); 
  item jsonb;
  qty integer; 
  price numeric; 
  rate numeric; 
  subtotal numeric := 0; 
  gst numeric := 0; 
  balance numeric := 0;
  interstate boolean; 
  total numeric; 
  cgst numeric := 0; 
  sgst numeric := 0;
BEGIN
  PERFORM public.assert_sales_access(p_tenant);
  IF public.get_auth_role() IN ('delivery','delivery_agent','manager','store_manager') THEN 
    RAISE EXCEPTION 'Billing permission required'; 
  END IF;
  IF inv_id IS NULL OR inv_id = '' THEN 
    RAISE EXCEPTION 'Invoice ID required'; 
  END IF;
  
  PERFORM pg_advisory_xact_lock(hashtextextended(p_tenant || ':invoice:' || inv_id, 0));
  IF EXISTS(SELECT 1 FROM public.invoices WHERE tenant_id = p_tenant AND invoice_id = inv_id) THEN 
    RETURN jsonb_build_object('invoiceId', inv_id, 'replayed', true); 
  END IF;
  
  SELECT current_outstanding INTO balance FROM public.shops WHERE tenant_id = p_tenant AND shop_id = shop FOR UPDATE;
  IF balance IS NULL THEN balance := 0; END IF;
  
  IF jsonb_typeof(p_invoice->'items') IS DISTINCT FROM 'array' OR jsonb_array_length(p_invoice->'items') = 0 THEN 
    RAISE EXCEPTION 'Invoice items required'; 
  END IF;
  
  interstate := COALESCE(p_invoice->'seller'->>'stateCode', p_invoice->'seller_details'->>'stateCode', '27') <> 
                COALESCE(p_invoice->'buyer'->>'stateCode', p_invoice->'buyer_details'->>'stateCode', '27');
                
  FOR item IN SELECT * FROM jsonb_array_elements(p_invoice->'items') LOOP
    qty := (item->>'quantity')::integer; 
    price := COALESCE(item->>'unitPrice', item->>'rate')::numeric;
    rate := CASE WHEN COALESCE(p_invoice->>'invoiceType', p_invoice->>'invoice_type') IN ('estimate', 'estimated', 'non_gst', 'NON_GST') THEN 0 
                 ELSE COALESCE((item->>'gstRate')::numeric, 0) END;
    IF qty IS NULL OR qty <= 0 OR price IS NULL OR price < 0 OR rate < 0 OR rate > 100 THEN 
      RAISE EXCEPTION 'Invalid invoice item'; 
    END IF;
    subtotal := subtotal + round(qty * price, 2);
    IF interstate THEN 
      gst := gst + round(qty * price * rate / 100, 2);
    ELSE 
      cgst := cgst + round(qty * price * rate / 200, 2); 
      sgst := sgst + round(qty * price * rate / 200, 2); 
    END IF;
    UPDATE public.products 
    SET stock_quantity = GREATEST(0, stock_quantity - qty) 
    WHERE tenant_id = p_tenant AND product_id = COALESCE(item->>'productId', item->>'product_id');
  END LOOP;
  
  total := subtotal + gst + cgst + sgst;
  
  INSERT INTO public.invoices(
    invoice_id, invoice_number, tenant_id, order_id, shop_id, invoice_type, 
    seller_details, buyer_details, items, taxable_amount, cgst, sgst, igst, total_gst, grand_total, amount_due
  ) VALUES (
    inv_id, 
    COALESCE(p_invoice->>'invoiceNumber', p_invoice->>'invoice_number', inv_id), 
    p_tenant, 
    NULLIF(COALESCE(p_invoice->>'orderId', p_invoice->>'order_id'), ''), 
    shop, 
    COALESCE(p_invoice->>'invoiceType', p_invoice->>'invoice_type', 'gst'), 
    COALESCE(p_invoice->'seller', p_invoice->'seller_details', '{}'::jsonb), 
    COALESCE(p_invoice->'buyer', p_invoice->'buyer_details', '{}'::jsonb), 
    p_invoice->'items', 
    subtotal, cgst, sgst, gst, gst + cgst + sgst, total, total
  );
  
  UPDATE public.shops SET current_outstanding = balance + total WHERE tenant_id = p_tenant AND shop_id = shop;
  
  INSERT INTO public.ledger_entries(entry_id, tenant_id, shop_id, invoice_id, transaction_type, debit, credit, balance_after, description)
  VALUES('INV-' || inv_id, p_tenant, shop, inv_id, 'invoice', total, 0, balance + total, 'Invoice ' || inv_id);
  
  RETURN jsonb_build_object('invoiceId', inv_id, 'grandTotal', total, 'balanceAfter', balance + total);
END $$;

-- 4. Grant EXECUTE permissions on all billing & order RPCs to anon, authenticated, and service_role
GRANT EXECUTE ON FUNCTION public.record_invoice(text, jsonb) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.record_payment(text, jsonb) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.cancel_invoice(text, text) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.sync_save_order(text, text, jsonb) TO anon, authenticated, service_role;

COMMIT;
-- <<< END MIGRATION: 20261103000000_fix_invoice_and_order_permissions.sql

-- >>> BEGIN MIGRATION: 20261103000001_fix_handle_new_user_default_role.sql
-- ==============================================================================
-- Migration: 20261103000001_fix_handle_new_user_default_role.sql
-- Fix handle_new_user trigger so new agency registrations get role 'owner' by default
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.handle_new_user() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_role VARCHAR;
  v_tenant_id VARCHAR;
  v_name VARCHAR;
BEGIN
  v_role := COALESCE(
    NEW.raw_app_meta_data->>'role',
    NEW.raw_user_meta_data->>'role',
    'owner'
  );
  v_tenant_id := COALESCE(
    NEW.raw_app_meta_data->>'tenant_id',
    NEW.raw_user_meta_data->>'tenant_id'
  );
  v_name := COALESCE(
    NEW.raw_user_meta_data->>'name',
    NEW.raw_user_meta_data->>'full_name',
    split_part(NEW.email, '@', 1),
    'User'
  );

  INSERT INTO public.profiles(id, name, email, phone, role, tenant_id, account_status, is_active)
  VALUES (
    NEW.id,
    v_name,
    NEW.email,
    NEW.phone,
    v_role,
    v_tenant_id,
    'active',
    true
  )
  ON CONFLICT (id) DO UPDATE SET
    email = EXCLUDED.email,
    role = CASE
      WHEN public.profiles.role IS NULL OR public.profiles.role = 'sales_person'
      THEN EXCLUDED.role
      ELSE public.profiles.role
    END,
    tenant_id = COALESCE(EXCLUDED.tenant_id, public.profiles.tenant_id),
    updated_at = now();

  RETURN NEW;
END $$;
-- <<< END MIGRATION: 20261103000001_fix_handle_new_user_default_role.sql

-- >>> BEGIN MIGRATION: 20261113000000_fix_rls_security_audit.sql
-- Migration: Fix RLS security vulnerabilities found in audit
-- Date: 2026-11-13
-- Issues: Remove auth.uid() IS NULL (anon write access), fix order_items tenant isolation

-- ============================================================
-- 1. Drop all policies that allow unauthenticated (anon) writes
-- ============================================================

-- Tenants
DROP POLICY IF EXISTS "tenants_select_rbac" ON public.tenants;
DROP POLICY IF EXISTS "tenants_insert_rbac" ON public.tenants;
DROP POLICY IF EXISTS "tenants_update_rbac" ON public.tenants;
DROP POLICY IF EXISTS "tenants_delete_rbac" ON public.tenants;

CREATE POLICY "tenants_select_rbac" ON public.tenants FOR SELECT TO authenticated
  USING (public.is_super_admin() OR tenant_id = public.get_auth_tenant_id());

CREATE POLICY "tenants_insert_rbac" ON public.tenants FOR INSERT TO authenticated
  WITH CHECK (public.is_super_admin() OR public.get_auth_role() IN ('owner', 'distributor'));

CREATE POLICY "tenants_update_rbac" ON public.tenants FOR UPDATE TO authenticated
  USING (public.is_super_admin() OR (tenant_id = public.get_auth_tenant_id() AND public.get_auth_role() IN ('owner', 'distributor')));

CREATE POLICY "tenants_delete_rbac" ON public.tenants FOR DELETE TO authenticated
  USING (public.is_super_admin());

-- Profiles
DROP POLICY IF EXISTS "profiles_select_rbac" ON public.profiles;
DROP POLICY IF EXISTS "profiles_insert_rbac" ON public.profiles;
DROP POLICY IF EXISTS "profiles_update_rbac" ON public.profiles;

CREATE POLICY "profiles_select_rbac" ON public.profiles FOR SELECT TO authenticated
  USING (public.is_super_admin() OR tenant_id = public.get_auth_tenant_id() OR id = auth.uid());

CREATE POLICY "profiles_insert_rbac" ON public.profiles FOR INSERT TO authenticated
  WITH CHECK (public.is_super_admin() OR id = auth.uid());

CREATE POLICY "profiles_update_rbac" ON public.profiles FOR UPDATE TO authenticated
  USING (public.is_super_admin() OR id = auth.uid() OR (tenant_id = public.get_auth_tenant_id() AND public.get_auth_role() IN ('owner', 'distributor')));

-- Platform settings — super admin only
DROP POLICY IF EXISTS "platform_settings_read" ON public.platform_settings;
DROP POLICY IF EXISTS "platform_settings_write" ON public.platform_settings;

CREATE POLICY "platform_settings_read" ON public.platform_settings FOR SELECT TO authenticated
  USING (TRUE);

CREATE POLICY "platform_settings_write" ON public.platform_settings FOR ALL TO authenticated
  USING (public.is_super_admin())
  WITH CHECK (public.is_super_admin());

-- ============================================================
-- 2. Fix order_items — add tenant isolation via join to orders
-- ============================================================

DROP POLICY IF EXISTS "order_items_select_rbac" ON public.order_items;
DROP POLICY IF EXISTS "order_items_write_rbac" ON public.order_items;
DROP POLICY IF EXISTS "order_items_read" ON public.order_items;

CREATE POLICY "order_items_select_tenant" ON public.order_items FOR SELECT TO authenticated
  USING (
    public.is_super_admin()
    OR EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_items.order_id
        AND o.tenant_id = public.get_auth_tenant_id()
    )
  );

CREATE POLICY "order_items_write_tenant" ON public.order_items FOR ALL TO authenticated
  USING (
    public.is_super_admin()
    OR EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_items.order_id
        AND o.tenant_id = public.get_auth_tenant_id()
    )
  )
  WITH CHECK (
    public.is_super_admin()
    OR EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_items.order_id
        AND o.tenant_id = public.get_auth_tenant_id()
    )
  );

-- ============================================================
-- 3. Fix financial_guards trigger to use auth.role() instead of current_user
-- ============================================================

CREATE OR REPLACE FUNCTION public.protect_shop_balance()
RETURNS TRIGGER AS $$
BEGIN
  -- Only enforce for authenticated users, not service role
  IF (SELECT auth.role()) = 'authenticated' THEN
    IF OLD.current_outstanding IS DISTINCT FROM NEW.current_outstanding THEN
      -- Allow the change but ensure it's been properly computed
      IF NEW.current_outstanding < 0 THEN
        NEW.current_outstanding := 0;
      END IF;
    END IF;
  END IF;
  -- BEFORE DELETE triggers must return OLD; returning NEW (NULL) cancels the delete.
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
-- <<< END MIGRATION: 20261113000000_fix_rls_security_audit.sql

-- >>> BEGIN MIGRATION: 20261122000000_onboard_agency_owner.sql
-- Migration: onboard_agency_owner
-- Date: 2026-11-22
--
-- Lets a signed-in user who does NOT yet belong to any agency create their
-- own agency and become its owner — without the service-role key in the app.
-- Used by Google sign-up (the auth user already exists) and by email sign-up.
--
-- Safety:
--   * Caller must be authenticated (auth.uid()).
--   * Works only while the caller's profile has no tenant_id, so it can never
--     be used to hop into, or re-point, an existing agency.
--   * The tenant id is generated server-side; the client cannot choose it.
--   * Runs as SECURITY DEFINER so it may set profiles.tenant_id, which the
--     protect_profile_authority trigger otherwise blocks for end users.

BEGIN;

-- Enforce the authority guard on direct client writes (which run as the
-- `authenticated` DB role) but let trusted SECURITY DEFINER functions such as
-- onboard_agency_owner perform their controlled update. Previously the check
-- used auth.role(), which is the JWT claim and stays 'authenticated' even
-- inside definer functions, so no RPC could ever assign a tenant.
CREATE OR REPLACE FUNCTION public.protect_profile_authority() RETURNS trigger
LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  IF current_user = 'authenticated' AND NOT public.is_super_admin() AND
    (NEW.role, NEW.tenant_id, NEW.account_status, NEW.is_active) IS DISTINCT FROM
    (OLD.role, OLD.tenant_id, OLD.account_status, OLD.is_active) THEN
    RAISE EXCEPTION 'Role, membership and account status are administrator-managed';
  END IF;
  RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION public.onboard_agency_owner(
  p_business_name text,
  p_contact_person text,
  p_mobile text,
  p_city text,
  p_gstin text DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_profile public.profiles;
  v_email text;
  v_slug text;
  v_tenant_id text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Sign in required';
  END IF;
  IF COALESCE(trim(p_business_name), '') = '' OR COALESCE(trim(p_contact_person), '') = ''
     OR COALESCE(trim(p_mobile), '') = '' OR COALESCE(trim(p_city), '') = '' THEN
    RAISE EXCEPTION 'Agency name, owner name, mobile and city are required';
  END IF;

  SELECT email INTO v_email FROM auth.users WHERE id = v_uid;

  -- Ensure a profile row exists (handle_new_user normally creates it).
  INSERT INTO public.profiles (id, name, email, role, account_status, is_active)
  VALUES (v_uid, trim(p_contact_person), v_email, 'owner', 'active', true)
  ON CONFLICT (id) DO NOTHING;

  SELECT * INTO v_profile FROM public.profiles WHERE id = v_uid FOR UPDATE;
  IF v_profile.tenant_id IS NOT NULL THEN
    RAISE EXCEPTION 'This account already belongs to an agency';
  END IF;

  v_slug := left(regexp_replace(lower(trim(p_business_name)), '[^a-z0-9]+', '_', 'g'), 24);
  v_tenant_id := 'tenant_' || v_slug || '_' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 8);

  INSERT INTO public.tenants (tenant_id, business_name, contact_person, email, mobile, city, gstin,
                              plan_id, subscription_status, is_active)
  VALUES (v_tenant_id, trim(p_business_name), trim(p_contact_person), v_email, trim(p_mobile), trim(p_city),
          NULLIF(upper(trim(COALESCE(p_gstin, ''))), ''), 'free', 'freemium', true);

  UPDATE public.profiles
     SET tenant_id = v_tenant_id,
         role = 'owner',
         name = COALESCE(NULLIF(trim(p_contact_person), ''), name),
         phone = COALESCE(NULLIF(trim(p_mobile), ''), phone),
         account_status = 'active',
         is_active = true,
         updated_at = now()
   WHERE id = v_uid;

  RETURN jsonb_build_object('tenant_id', v_tenant_id, 'uid', v_uid);
END $$;

REVOKE ALL ON FUNCTION public.onboard_agency_owner(text, text, text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.onboard_agency_owner(text, text, text, text, text) TO authenticated;

COMMIT;
-- <<< END MIGRATION: 20261122000000_onboard_agency_owner.sql

-- >>> BEGIN MIGRATION: 20261123000000_admin_platform_hardening.sql
-- ============================================================================
-- 20261123000000_admin_platform_hardening.sql
--
-- Security + correctness fixes found in the 2026-11-23 admin/backend audit.
-- Idempotent: safe to run whether or not 20261113000000 applied cleanly.
--
--   1. Profile authority comes ONLY from app_metadata (server-controlled).
--      user_metadata is user-editable (supabase.auth.updateUser) and was used
--      to self-promote to super_admin / hop tenants. Trigger now fires on
--      INSERT only, and never rewrites role/tenant of an existing profile.
--   2. Billing RPCs no longer run for anonymous callers (anon key is public).
--   3. RLS policies from 20261113 rebuilt with correct types; platform
--      settings readable only for published rows + the caller's own tenant.
--   4. protect_shop_balance no longer silently cancels DELETEs.
--   5. Coupons moved to an admin-only settings row (were publicly readable).
--   6. Admin audit log table, platform stats + integrity report RPCs,
--      manual checkout settlement RPC.
--
-- After applying, review who holds super_admin:
--   SELECT id, email, role, tenant_id FROM public.profiles WHERE role = 'super_admin';
-- ============================================================================
BEGIN;

-- ----------------------------------------------------------------------------
-- 1. PROFILE PROVISIONING
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_new_user() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_role text := NULLIF(NEW.raw_app_meta_data->>'role', '');
  v_tenant text := NULLIF(NEW.raw_app_meta_data->>'tenant_id', '');
BEGIN
  -- Self-registered users become owners of no agency; they create one via
  -- onboard_agency_owner(). Staff/admin roles are only ever set by the
  -- trusted backend through app_metadata.
  IF v_role IS NULL OR v_role NOT IN ('super_admin','owner','distributor','sales_person','accountant','delivery_agent','manager') THEN
    v_role := 'owner';
  END IF;
  IF v_tenant IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.tenants WHERE tenant_id = v_tenant) THEN
    v_tenant := NULL;
  END IF;

  INSERT INTO public.profiles (id, name, email, phone, role, tenant_id, account_status, is_active)
  VALUES (
    NEW.id,
    COALESCE(NULLIF(NEW.raw_user_meta_data->>'name', ''), NULLIF(NEW.raw_user_meta_data->>'full_name', ''), split_part(NEW.email, '@', 1), 'User'),
    NEW.email, NEW.phone, v_role, v_tenant, 'active', true
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Keep profile e-mail in sync without touching authority columns.
CREATE OR REPLACE FUNCTION public.sync_profile_email() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  UPDATE public.profiles SET email = NEW.email, updated_at = now() WHERE id = NEW.id;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS on_auth_user_email_changed ON auth.users;
CREATE TRIGGER on_auth_user_email_changed
  AFTER UPDATE OF email ON auth.users
  FOR EACH ROW WHEN (OLD.email IS DISTINCT FROM NEW.email)
  EXECUTE FUNCTION public.sync_profile_email();

-- ----------------------------------------------------------------------------
-- 2. BILLING RPC ACCESS
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.assert_sales_access(p_tenant text) RETURNS void
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF auth.role() = 'service_role' THEN RETURN; END IF;
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF NOT public.is_super_admin() AND (
       p_tenant IS DISTINCT FROM public.get_auth_tenant_id()
       OR COALESCE(public.get_auth_role(), '') NOT IN ('owner','distributor','sales_person','salesman','accountant','delivery_agent','delivery','manager','store_manager')
     ) THEN
    RAISE EXCEPTION 'Unauthorized tenant operation';
  END IF;
  -- Freemium guarantee: an expired plan never blocks core selling. Only an
  -- administrator suspension does.
  IF NOT EXISTS (
    SELECT 1 FROM public.tenants
    WHERE tenant_id = p_tenant AND is_active
      AND COALESCE(subscription_status, 'active') NOT IN ('suspended','cancelled','paused')
  ) THEN
    RAISE EXCEPTION 'Tenant is inactive';
  END IF;
END $$;

CREATE OR REPLACE FUNCTION public.record_invoice(p_tenant text, p_invoice jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  inv_id text := COALESCE(p_invoice->>'invoiceId', p_invoice->>'invoice_id');
  shop text := COALESCE(p_invoice->>'shopId', p_invoice->>'shop_id');
  item jsonb; qty integer; price numeric; rate numeric;
  subtotal numeric := 0; gst numeric := 0; cgst numeric := 0; sgst numeric := 0;
  balance numeric; interstate boolean; total numeric;
BEGIN
  PERFORM public.assert_sales_access(p_tenant);
  IF public.get_auth_role() IN ('delivery','delivery_agent','manager','store_manager') THEN
    RAISE EXCEPTION 'Billing permission required';
  END IF;
  IF inv_id IS NULL OR inv_id = '' THEN RAISE EXCEPTION 'Invoice ID required'; END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended(p_tenant || ':invoice:' || inv_id, 0));
  IF EXISTS (SELECT 1 FROM public.invoices WHERE tenant_id = p_tenant AND invoice_id = inv_id) THEN
    RETURN jsonb_build_object('invoiceId', inv_id, 'replayed', true);
  END IF;

  SELECT current_outstanding INTO balance FROM public.shops WHERE tenant_id = p_tenant AND shop_id = shop FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Shop not found'; END IF;
  balance := COALESCE(balance, 0);

  IF jsonb_typeof(p_invoice->'items') IS DISTINCT FROM 'array' OR jsonb_array_length(p_invoice->'items') = 0 THEN
    RAISE EXCEPTION 'Invoice items required';
  END IF;

  interstate := COALESCE(p_invoice->'seller'->>'stateCode', p_invoice->'seller_details'->>'stateCode', '27')
             <> COALESCE(p_invoice->'buyer'->>'stateCode', p_invoice->'buyer_details'->>'stateCode', '27');

  FOR item IN SELECT * FROM jsonb_array_elements(p_invoice->'items') LOOP
    qty := (item->>'quantity')::integer;
    price := COALESCE(item->>'unitPrice', item->>'rate')::numeric;
    rate := CASE WHEN COALESCE(p_invoice->>'invoiceType', p_invoice->>'invoice_type') IN ('estimate','estimated','non_gst','NON_GST') THEN 0
                 ELSE COALESCE((item->>'gstRate')::numeric, 0) END;
    IF qty IS NULL OR qty <= 0 OR price IS NULL OR price < 0 OR rate < 0 OR rate > 100 THEN
      RAISE EXCEPTION 'Invalid invoice item';
    END IF;
    subtotal := subtotal + round(qty * price, 2);
    IF interstate THEN gst := gst + round(qty * price * rate / 100, 2);
    ELSE cgst := cgst + round(qty * price * rate / 200, 2); sgst := sgst + round(qty * price * rate / 200, 2); END IF;
    -- Offline-first: stock never goes negative, oversell is allowed (mobile
    -- reconciles stock from purchases). Unknown products are ignored.
    UPDATE public.products SET stock_quantity = GREATEST(0, stock_quantity - qty)
     WHERE tenant_id = p_tenant AND product_id = COALESCE(item->>'productId', item->>'product_id');
  END LOOP;

  total := subtotal + gst + cgst + sgst;
  INSERT INTO public.invoices (invoice_id, invoice_number, tenant_id, order_id, shop_id, invoice_type,
    seller_details, buyer_details, items, taxable_amount, cgst, sgst, igst, total_gst, grand_total, amount_due)
  VALUES (inv_id, COALESCE(p_invoice->>'invoiceNumber', p_invoice->>'invoice_number', inv_id), p_tenant,
    NULLIF(COALESCE(p_invoice->>'orderId', p_invoice->>'order_id'), ''), shop,
    COALESCE(p_invoice->>'invoiceType', p_invoice->>'invoice_type', 'gst'),
    COALESCE(p_invoice->'seller', p_invoice->'seller_details', '{}'::jsonb),
    COALESCE(p_invoice->'buyer', p_invoice->'buyer_details', '{}'::jsonb),
    p_invoice->'items', subtotal, cgst, sgst, gst, gst + cgst + sgst, total, total);

  UPDATE public.shops SET current_outstanding = balance + total WHERE tenant_id = p_tenant AND shop_id = shop;
  INSERT INTO public.ledger_entries (entry_id, tenant_id, shop_id, invoice_id, transaction_type, debit, credit, balance_after, description)
  VALUES ('INV-' || inv_id, p_tenant, shop, inv_id, 'invoice', total, 0, balance + total, 'Invoice ' || inv_id);

  RETURN jsonb_build_object('invoiceId', inv_id, 'grandTotal', total, 'balanceAfter', balance + total);
END $$;

REVOKE ALL ON FUNCTION public.record_invoice(text, jsonb) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.record_payment(text, jsonb) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.cancel_invoice(text, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.sync_save_order(text, text, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_invoice(text, jsonb) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.record_payment(text, jsonb) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.cancel_invoice(text, text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.sync_save_order(text, text, jsonb) TO authenticated, service_role;

-- ----------------------------------------------------------------------------
-- 3. RLS POLICIES (rebuild the ones 20261113 attempted, with correct types)
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "tenants_insert_rbac" ON public.tenants;   -- agencies are created via onboard_agency_owner / backend
DROP POLICY IF EXISTS "tenants_select_rbac" ON public.tenants;
DROP POLICY IF EXISTS "tenants_update_rbac" ON public.tenants;
DROP POLICY IF EXISTS "tenants_delete_rbac" ON public.tenants;
CREATE POLICY "tenants_select_rbac" ON public.tenants FOR SELECT TO authenticated
  USING (public.is_super_admin() OR tenant_id = public.get_auth_tenant_id());
CREATE POLICY "tenants_update_rbac" ON public.tenants FOR UPDATE TO authenticated
  USING (public.is_super_admin() OR (tenant_id = public.get_auth_tenant_id() AND public.get_auth_role() IN ('owner','distributor')))
  WITH CHECK (public.is_super_admin() OR tenant_id = public.get_auth_tenant_id());
CREATE POLICY "tenants_delete_rbac" ON public.tenants FOR DELETE TO authenticated
  USING (public.is_super_admin());

DROP POLICY IF EXISTS "profiles_select_rbac" ON public.profiles;
DROP POLICY IF EXISTS "profiles_insert_rbac" ON public.profiles;
DROP POLICY IF EXISTS "profiles_update_rbac" ON public.profiles;
CREATE POLICY "profiles_select_rbac" ON public.profiles FOR SELECT TO authenticated
  USING (public.is_super_admin() OR id = auth.uid() OR tenant_id = public.get_auth_tenant_id());
CREATE POLICY "profiles_insert_rbac" ON public.profiles FOR INSERT TO authenticated
  WITH CHECK (public.is_super_admin() OR id = auth.uid());
-- protect_profile_authority still blocks role / tenant / status changes by non-admins.
CREATE POLICY "profiles_update_rbac" ON public.profiles FOR UPDATE TO authenticated
  USING (public.is_super_admin() OR id = auth.uid() OR (tenant_id = public.get_auth_tenant_id() AND public.get_auth_role() IN ('owner','distributor')))
  WITH CHECK (public.is_super_admin() OR id = auth.uid() OR tenant_id = public.get_auth_tenant_id());

DROP POLICY IF EXISTS "order_items_select_tenant" ON public.order_items;
DROP POLICY IF EXISTS "order_items_write_tenant" ON public.order_items;
CREATE POLICY "order_items_select_tenant" ON public.order_items FOR SELECT TO authenticated
  USING (public.is_super_admin() OR EXISTS (
    SELECT 1 FROM public.orders o WHERE o.id = order_items.order_id AND o.tenant_id = public.get_auth_tenant_id()));
CREATE POLICY "order_items_write_tenant" ON public.order_items FOR ALL TO authenticated
  USING (public.is_super_admin() OR EXISTS (
    SELECT 1 FROM public.orders o WHERE o.id = order_items.order_id AND o.tenant_id = public.get_auth_tenant_id()))
  WITH CHECK (public.is_super_admin() OR EXISTS (
    SELECT 1 FROM public.orders o WHERE o.id = order_items.order_id AND o.tenant_id = public.get_auth_tenant_id()));

-- Platform settings: published rows for everyone, own-tenant rows for members,
-- everything else (coupons, gateway_config, other tenants) admin only.
DROP POLICY IF EXISTS "platform_settings_read" ON public.platform_settings;
DROP POLICY IF EXISTS "platform_settings_write" ON public.platform_settings;
DROP POLICY IF EXISTS "public_gateway_metadata" ON public.platform_settings;
DROP POLICY IF EXISTS "published_settings" ON public.platform_settings;
CREATE POLICY "published_settings" ON public.platform_settings FOR SELECT TO anon, authenticated
  USING (id IN ('pricing_and_plans','remote_config','broadcast','general_settings'));
CREATE POLICY "platform_settings_write" ON public.platform_settings FOR ALL TO authenticated
  USING (public.is_super_admin()) WITH CHECK (public.is_super_admin());
-- (tenant_settings and admin_all from 20261026000000 remain in force.)

-- ----------------------------------------------------------------------------
-- 4. SHOP BALANCE GUARD
-- ----------------------------------------------------------------------------
-- The mobile client still writes current_outstanding directly, so balances
-- are clamped (not blocked). The previous version returned NEW for DELETE,
-- which is NULL and silently cancelled every shop delete and tenant cascade.
CREATE OR REPLACE FUNCTION public.protect_shop_balance() RETURNS trigger
LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF current_user = 'authenticated' AND NOT public.is_super_admin()
       AND EXISTS (SELECT 1 FROM public.invoices WHERE tenant_id = OLD.tenant_id AND shop_id = OLD.shop_id AND cancelled_at IS NULL AND amount_due > 0) THEN
      RAISE EXCEPTION 'A shop with unpaid invoices cannot be deleted';
    END IF;
    RETURN OLD;
  END IF;
  IF NEW.current_outstanding IS NULL OR NEW.current_outstanding < 0 THEN
    NEW.current_outstanding := GREATEST(COALESCE(NEW.current_outstanding, 0), 0);
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS protect_shop_balance ON public.shops;
CREATE TRIGGER protect_shop_balance BEFORE INSERT OR UPDATE OR DELETE ON public.shops
  FOR EACH ROW EXECUTE FUNCTION public.protect_shop_balance();

-- ----------------------------------------------------------------------------
-- 5. COUPONS: move out of the public pricing row
-- ----------------------------------------------------------------------------
INSERT INTO public.platform_settings (id, data, updated_at)
SELECT 'coupons', jsonb_build_object('coupons', COALESCE(data->'coupons', '[]'::jsonb)), now()
FROM public.platform_settings WHERE id = 'pricing_and_plans'
ON CONFLICT (id) DO NOTHING;
UPDATE public.platform_settings SET data = data - 'coupons' WHERE id = 'pricing_and_plans' AND data ? 'coupons';

-- Hardware fulfilment tracking fields used by the admin console.
ALTER TABLE public.printer_hardware_orders ADD COLUMN IF NOT EXISTS courier_name text;
ALTER TABLE public.printer_hardware_orders ADD COLUMN IF NOT EXISTS notes text;
ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS items jsonb NOT NULL DEFAULT '[]';

-- ----------------------------------------------------------------------------
-- 6. ADMIN AUDIT LOG
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.admin_audit_logs (
  id bigserial PRIMARY KEY,
  created_at timestamptz NOT NULL DEFAULT now(),
  category text NOT NULL DEFAULT 'ADMIN',
  action text NOT NULL,
  details text NOT NULL DEFAULT '',
  actor_id uuid,
  actor_email text,
  ip text,
  status text NOT NULL DEFAULT 'success',
  target text
);
CREATE INDEX IF NOT EXISTS idx_admin_audit_logs_created ON public.admin_audit_logs (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_admin_audit_logs_category ON public.admin_audit_logs (category, created_at DESC);
ALTER TABLE public.admin_audit_logs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS admin_audit_read ON public.admin_audit_logs;
CREATE POLICY admin_audit_read ON public.admin_audit_logs FOR SELECT TO authenticated USING (public.is_super_admin());
-- Inserts happen only through the service-role backend; no UPDATE/DELETE policy (append-only).

-- ----------------------------------------------------------------------------
-- 7. ADMIN RPCs (service role only)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_platform_stats() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE result jsonb;
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Trusted backend required'; END IF;
  SELECT COALESCE(jsonb_object_agg(t.tenant_id, jsonb_build_object(
    'orders', COALESCE(o.cnt, 0),
    'orderValue', COALESCE(o.total, 0),
    'invoiced', COALESCE(i.total, 0),
    'collected', COALESCE(p.total, 0),
    'outstanding', COALESCE(s.outstanding, 0),
    'shops', COALESCE(s.cnt, 0),
    'users', COALESCE(u.cnt, 0),
    'lastOrderAt', o.last_at
  )), '{}'::jsonb) INTO result
  FROM public.tenants t
  LEFT JOIN (SELECT tenant_id, count(*) cnt, sum(grand_total) total, max(order_date) last_at FROM public.orders WHERE status <> 'cancelled' GROUP BY tenant_id) o ON o.tenant_id = t.tenant_id
  LEFT JOIN (SELECT tenant_id, sum(grand_total) total FROM public.invoices WHERE cancelled_at IS NULL GROUP BY tenant_id) i ON i.tenant_id = t.tenant_id
  LEFT JOIN (SELECT tenant_id, sum(amount) total FROM public.payments WHERE status = 'success' GROUP BY tenant_id) p ON p.tenant_id = t.tenant_id
  LEFT JOIN (SELECT tenant_id, count(*) cnt, sum(current_outstanding) outstanding FROM public.shops GROUP BY tenant_id) s ON s.tenant_id = t.tenant_id
  LEFT JOIN (SELECT tenant_id, count(*) cnt FROM public.profiles GROUP BY tenant_id) u ON u.tenant_id = t.tenant_id;
  RETURN result;
END $$;

-- Ledger integrity: shops whose cached balance differs from their ledger.
CREATE OR REPLACE FUNCTION public.admin_integrity_report() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE drift jsonb; counts jsonb;
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Trusted backend required'; END IF;
  SELECT COALESCE(jsonb_agg(x ORDER BY abs(x.difference) DESC), '[]'::jsonb) INTO drift FROM (
    SELECT s.tenant_id, s.shop_id, s.shop_name, s.current_outstanding AS cached,
           COALESCE(l.balance, 0) AS ledger, round(s.current_outstanding - COALESCE(l.balance, 0), 2) AS difference
    FROM public.shops s
    LEFT JOIN (SELECT tenant_id, shop_id, sum(COALESCE(debit,0) - COALESCE(credit,0)) balance FROM public.ledger_entries GROUP BY tenant_id, shop_id) l
      ON l.tenant_id = s.tenant_id AND l.shop_id = s.shop_id
    WHERE abs(s.current_outstanding - COALESCE(l.balance, 0)) >= 0.01
    LIMIT 200
  ) x;
  SELECT jsonb_build_object(
    'tenants', (SELECT count(*) FROM public.tenants),
    'profiles', (SELECT count(*) FROM public.profiles),
    'orphanProfiles', (SELECT count(*) FROM public.profiles p WHERE p.tenant_id IS NULL AND p.role <> 'super_admin'),
    'shops', (SELECT count(*) FROM public.shops),
    'orders', (SELECT count(*) FROM public.orders),
    'invoices', (SELECT count(*) FROM public.invoices),
    'payments', (SELECT count(*) FROM public.payments),
    'ledger_entries', (SELECT count(*) FROM public.ledger_entries),
    'printer_hardware_orders', (SELECT count(*) FROM public.printer_hardware_orders),
    'subscription_checkouts', (SELECT count(*) FROM public.subscription_checkouts)
  ) INTO counts;
  RETURN jsonb_build_object('counts', counts, 'ledgerDrift', drift, 'checkedAt', now());
END $$;

-- Manual settlement for an offline payment (bank transfer / UPI outside the
-- gateway). Records the reference and extends the subscription.
CREATE OR REPLACE FUNCTION public.admin_settle_checkout_manual(p_id uuid, p_reference text, p_mode text DEFAULT 'manual')
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE checkout public.subscription_checkouts; tenant public.tenants; expiry timestamptz; days_int integer;
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Trusted backend required'; END IF;
  IF COALESCE(trim(p_reference), '') = '' THEN RAISE EXCEPTION 'Payment reference required'; END IF;
  SELECT * INTO checkout FROM public.subscription_checkouts WHERE id = p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Checkout not found'; END IF;
  IF checkout.status = 'paid' THEN
    RETURN jsonb_build_object('id', p_id, 'status', 'paid', 'expiresAt', checkout.subscription_end_date, 'replayed', true);
  END IF;
  days_int := COALESCE((checkout.quote->>'days')::integer, 0);
  IF days_int <= 0 THEN RAISE EXCEPTION 'Invalid plan duration'; END IF;
  SELECT * INTO tenant FROM public.tenants WHERE tenant_id = checkout.tenant_id FOR UPDATE;
  expiry := greatest(now(), COALESCE(tenant.subscription_end_date, now())) + make_interval(days => days_int);
  UPDATE public.tenants SET plan_id = checkout.quote->>'planId',
    subscription_status = CASE WHEN (checkout.quote->>'trial')::boolean THEN 'trial' ELSE 'active' END,
    subscription_end_date = expiry, is_active = true,
    max_users = (checkout.quote->>'maxUsers')::integer, max_shops = (checkout.quote->>'maxShops')::integer
  WHERE tenant_id = checkout.tenant_id;
  IF jsonb_array_length(COALESCE(checkout.quote->'hardware', '[]'::jsonb)) > 0 THEN
    INSERT INTO public.printer_hardware_orders(order_id, tenant_id, business_name, contact_person, phone, shipping_address, printer_model, quantity, unit_price, total_amount, payment_status, fulfillment_status)
    VALUES (p_id::text, checkout.tenant_id, tenant.business_name, COALESCE(tenant.contact_person, ''), tenant.mobile,
      checkout.quote->>'shippingAddress', (SELECT string_agg(value->>'title', ', ') FROM jsonb_array_elements(checkout.quote->'hardware')),
      1, (checkout.quote->>'hardwareAmount')::numeric / 100, (checkout.quote->>'hardwareAmount')::numeric / 100, 'paid', 'processing')
    ON CONFLICT (order_id) DO NOTHING;
  END IF;
  UPDATE public.subscription_checkouts
     SET status = 'paid', payment_id = left(COALESCE(p_mode, 'manual') || ':' || trim(p_reference), 120), paid_at = now(), subscription_end_date = expiry
   WHERE id = p_id;
  RETURN jsonb_build_object('id', p_id, 'status', 'paid', 'expiresAt', expiry);
END $$;

REVOKE ALL ON FUNCTION public.admin_platform_stats() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.admin_integrity_report() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.admin_settle_checkout_manual(uuid, text, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_platform_stats() TO service_role;
GRANT EXECUTE ON FUNCTION public.admin_integrity_report() TO service_role;
GRANT EXECUTE ON FUNCTION public.admin_settle_checkout_manual(uuid, text, text) TO service_role;

COMMIT;
-- <<< END MIGRATION: 20261123000000_admin_platform_hardening.sql

-- >>> BEGIN MIGRATION: 20261124000000_plan_entitlements.sql
-- ============================================================================
-- 20261124000000_plan_entitlements.sql
--
-- Removes the free plan and makes plans the single, server-enforced source of
-- what an agency may do.
--
--   1. Helpers that read the admin-managed plan catalog
--      (platform_settings.pricing_and_plans) and general settings
--      (platform_settings.general_settings: defaultPlanId = signup trial plan,
--      defaultTrialDays, trialGracePeriodDays).
--   2. Every new tenant starts on the admin's signup trial plan, whichever
--      signup path created it (onboard_agency_owner RPC, service-role insert,
--      admin API). There is no 'free' / 'freemium' plan any more.
--   3. Existing free / freemium tenants are moved to the signup plan and
--      marked EXPIRED (they must choose a plan).
--   4. Stored plans are upgraded to capabilities v2 so customers keep the
--      features the app never used to lock.
--   5. enforce_plan_entitlements(): BEFORE INSERT guard on shops, products,
--      orders and invoices. Blocks NEW records when the agency is suspended,
--      its plan/trial (+ grace) has ended (read-only), the plan does not
--      include the feature, or a plan limit is reached. Updates to existing
--      rows and payment collection keep working (read-only mode still lets
--      agencies collect dues). Super admins and the service-role backend are
--      never blocked.
--
-- Error messages start with PLAN_EXPIRED:, PLAN_FEATURE:, PLAN_LIMIT: or
-- ACCOUNT_SUSPENDED: so the app can show a friendly upgrade prompt.
-- Idempotent.
-- ============================================================================
BEGIN;

-- ----------------------------------------------------------------------------
-- 1. CATALOG HELPERS
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.platform_general_settings() RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT jsonb_build_object(
    'defaultPlanId', COALESCE(NULLIF(NULLIF(s.data->>'defaultPlanId', ''), 'free'), 'startup'),
    'defaultTrialDays', GREATEST(1, COALESCE(NULLIF(s.data->>'defaultTrialDays', '')::int, 14)),
    'trialGracePeriodDays', GREATEST(0, COALESCE(NULLIF(s.data->>'trialGracePeriodDays', '')::int, 3))
  )
  FROM (SELECT (SELECT data FROM public.platform_settings WHERE id = 'general_settings') AS data) s;
$$;

-- The plan tier JSON for a plan id, or NULL when the plan does not exist.
CREATE OR REPLACE FUNCTION public.platform_plan_tier(p_plan text) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT tier
  FROM public.platform_settings ps,
       LATERAL jsonb_array_elements(
         CASE WHEN jsonb_typeof(ps.data->'plans'->'tiers') = 'array' THEN ps.data->'plans'->'tiers'
              WHEN jsonb_typeof(ps.data->'tiers') = 'array' THEN ps.data->'tiers'
              ELSE '[]'::jsonb END) AS tier
  WHERE ps.id = 'pricing_and_plans' AND tier->>'id' = p_plan
  LIMIT 1;
$$;

-- Capabilities the app did not lock before v2 (granted to un-upgraded plans).
CREATE OR REPLACE FUNCTION public.plan_legacy_features() RETURNS text[]
LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['order_taking','estimate_bills','sales_returns','collections','purchases',
               'expenses','visits','staff_management','thermal_printer','reports'];
$$;

CREATE OR REPLACE FUNCTION public.plan_has_feature(p_tier jsonb, p_key text) RETURNS boolean
LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN p_tier IS NULL THEN true  -- unknown plan: limits fall back to tenant columns, features open
    WHEN COALESCE(p_tier->'allowedFeatures', '[]'::jsonb) ? p_key THEN true
    WHEN COALESCE(NULLIF(p_tier->>'featuresVersion', '')::int, 1) < 2 AND p_key = ANY(public.plan_legacy_features()) THEN true
    ELSE false
  END;
$$;

-- Plan limit (0 / missing = unlimited).
CREATE OR REPLACE FUNCTION public.plan_limit(p_tier jsonb, p_key text, p_fallback integer DEFAULT 0) RETURNS integer
LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(NULLIF(p_tier->>p_key, '')::numeric::int, p_fallback, 0);
$$;

-- 'ok' | 'expired' | 'suspended' for a tenant (trial grace applied).
CREATE OR REPLACE FUNCTION public.tenant_access_state(p_tenant text) RETURNS text
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE t public.tenants; grace int;
BEGIN
  SELECT * INTO t FROM public.tenants WHERE tenant_id = p_tenant;
  IF NOT FOUND THEN RETURN 'suspended'; END IF;
  IF t.is_active IS FALSE OR COALESCE(t.subscription_status, '') IN ('suspended','cancelled','paused') THEN
    RETURN 'suspended';
  END IF;
  IF COALESCE(t.subscription_status, '') IN ('expired','free','freemium') THEN RETURN 'expired'; END IF;
  IF t.subscription_end_date IS NOT NULL THEN
    grace := CASE WHEN t.subscription_status = 'trial'
                  THEN (public.platform_general_settings()->>'trialGracePeriodDays')::int ELSE 0 END;
    IF now() > t.subscription_end_date + make_interval(days => grace) THEN RETURN 'expired'; END IF;
  END IF;
  RETURN 'ok';
END $$;

-- ----------------------------------------------------------------------------
-- 2. SIGNUP TRIAL FOR EVERY NEW TENANT
-- ----------------------------------------------------------------------------
-- No column defaults that silently grant a plan (the original schema gave
-- every insert 'grow' for a year).
ALTER TABLE public.tenants ALTER COLUMN plan_id DROP DEFAULT;
ALTER TABLE public.tenants ALTER COLUMN subscription_end_date DROP DEFAULT;
ALTER TABLE public.tenants ALTER COLUMN subscription_status SET DEFAULT 'trial';

CREATE OR REPLACE FUNCTION public.apply_signup_trial() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE s jsonb; tier jsonb; plan text; days int;
BEGIN
  IF COALESCE(NEW.plan_id, '') IN ('', 'free')
     OR COALESCE(NEW.subscription_status, '') IN ('', 'free', 'freemium') THEN
    s := public.platform_general_settings();
    plan := s->>'defaultPlanId';
    tier := public.platform_plan_tier(plan);
    days := (s->>'defaultTrialDays')::int;
    NEW.plan_id := plan;
    NEW.subscription_status := 'trial';
    NEW.subscription_start_date := COALESCE(NEW.subscription_start_date, now());
    NEW.subscription_end_date := now() + make_interval(days => days);
    NEW.max_users := public.plan_limit(tier, 'maxStaff', public.plan_limit(tier, 'maxUsers', 1));
    NEW.max_shops := public.plan_limit(tier, 'maxShops', 200);
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS apply_signup_trial ON public.tenants;
CREATE TRIGGER apply_signup_trial BEFORE INSERT ON public.tenants
  FOR EACH ROW EXECUTE FUNCTION public.apply_signup_trial();

-- onboard_agency_owner: plan columns left empty -> apply_signup_trial fills them.
CREATE OR REPLACE FUNCTION public.onboard_agency_owner(
  p_business_name text,
  p_contact_person text,
  p_mobile text,
  p_city text,
  p_gstin text DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_profile public.profiles;
  v_email text;
  v_slug text;
  v_tenant_id text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Sign in required';
  END IF;
  IF COALESCE(trim(p_business_name), '') = '' OR COALESCE(trim(p_contact_person), '') = ''
     OR COALESCE(trim(p_mobile), '') = '' OR COALESCE(trim(p_city), '') = '' THEN
    RAISE EXCEPTION 'Agency name, owner name, mobile and city are required';
  END IF;

  SELECT email INTO v_email FROM auth.users WHERE id = v_uid;

  INSERT INTO public.profiles (id, name, email, role, account_status, is_active)
  VALUES (v_uid, trim(p_contact_person), v_email, 'owner', 'active', true)
  ON CONFLICT (id) DO NOTHING;

  SELECT * INTO v_profile FROM public.profiles WHERE id = v_uid FOR UPDATE;
  IF v_profile.tenant_id IS NOT NULL THEN
    RAISE EXCEPTION 'This account already belongs to an agency';
  END IF;

  v_slug := left(regexp_replace(lower(trim(p_business_name)), '[^a-z0-9]+', '_', 'g'), 24);
  v_tenant_id := 'tenant_' || v_slug || '_' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 8);

  INSERT INTO public.tenants (tenant_id, business_name, contact_person, email, mobile, city, gstin,
                              plan_id, subscription_status, is_active)
  VALUES (v_tenant_id, trim(p_business_name), trim(p_contact_person), v_email, trim(p_mobile), trim(p_city),
          NULLIF(upper(trim(COALESCE(p_gstin, ''))), ''), NULL, NULL, true);

  UPDATE public.profiles
     SET tenant_id = v_tenant_id,
         role = 'owner',
         name = COALESCE(NULLIF(trim(p_contact_person), ''), name),
         phone = COALESCE(NULLIF(trim(p_mobile), ''), phone),
         account_status = 'active',
         is_active = true,
         updated_at = now()
   WHERE id = v_uid;

  RETURN jsonb_build_object('tenant_id', v_tenant_id, 'uid', v_uid);
END $$;

REVOKE ALL ON FUNCTION public.onboard_agency_owner(text, text, text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.onboard_agency_owner(text, text, text, text, text) TO authenticated;

-- ----------------------------------------------------------------------------
-- 3. EXISTING FREE / FREEMIUM TENANTS -> signup plan, EXPIRED
-- ----------------------------------------------------------------------------
UPDATE public.tenants t
   SET plan_id = g.plan,
       subscription_status = 'expired',
       subscription_end_date = now(),
       max_users = public.plan_limit(public.platform_plan_tier(g.plan), 'maxStaff',
                     public.plan_limit(public.platform_plan_tier(g.plan), 'maxUsers', 1)),
       max_shops = public.plan_limit(public.platform_plan_tier(g.plan), 'maxShops', 200),
       updated_at = now()
  FROM (SELECT public.platform_general_settings()->>'defaultPlanId' AS plan) g
 WHERE COALESCE(t.plan_id, '') IN ('', 'free')
    OR COALESCE(t.subscription_status, '') IN ('free', 'freemium');

-- general_settings must never point signups at the old free plan.
UPDATE public.platform_settings
   SET data = jsonb_set(data, '{defaultPlanId}', '"startup"'), updated_at = now()
 WHERE id = 'general_settings' AND COALESCE(data->>'defaultPlanId', '') IN ('', 'free');

-- ----------------------------------------------------------------------------
-- 4. UPGRADE STORED PLANS TO CAPABILITIES v2
-- ----------------------------------------------------------------------------
UPDATE public.platform_settings ps
   SET data = jsonb_set(ps.data, '{plans,tiers}', (
         SELECT COALESCE(jsonb_agg(
           CASE WHEN COALESCE(NULLIF(tier->>'featuresVersion', '')::int, 1) >= 2 THEN tier
           ELSE tier
             || jsonb_build_object(
                  'featuresVersion', 2,
                  'maxStaff', COALESCE(tier->'maxStaff', tier->'maxUsers', '1'::jsonb),
                  'allowedFeatures', (
                    SELECT COALESCE(jsonb_agg(DISTINCT f), '[]'::jsonb) FROM (
                      SELECT jsonb_array_elements_text(COALESCE(tier->'allowedFeatures', '[]'::jsonb)) AS f
                      UNION SELECT unnest(public.plan_legacy_features())
                      -- Pre-v2 plans carry no capability keys: start from the
                      -- plan's defaults (see 20261126000001_restore_plan_features).
                      UNION SELECT unnest(CASE lower(COALESCE(tier->>'id', ''))
                        WHEN 'startup' THEN ARRAY['order_taking','estimate_bills','invoicing','sales_returns','collections','khata_ledger','purchases','expenses','visits','thermal_printer','reports','gst_reports','offline_sync','staff_management']
                        WHEN 'grow' THEN ARRAY['order_taking','estimate_bills','invoicing','sales_returns','collections','khata_ledger','purchases','expenses','visits','thermal_printer','reports','gst_reports','offline_sync','staff_management','dynamic_upi_qr','live_tracking','van_stock','bulk_import','multi_branch','priority_support']
                        WHEN 'enterprise' THEN ARRAY['order_taking','estimate_bills','invoicing','sales_returns','collections','khata_ledger','dynamic_upi_qr','purchases','expenses','visits','staff_management','thermal_printer','reports','gst_reports','offline_sync','bulk_import','live_tracking','van_stock','multi_van','multi_branch','custom_branding','custom_tax_slabs','admin_customization','audit_vault','priority_support','dedicated_manager']
                        ELSE ARRAY[]::text[] END)
                    ) x))
           END ORDER BY ord), '[]'::jsonb)
         FROM jsonb_array_elements(ps.data->'plans'->'tiers') WITH ORDINALITY AS e(tier, ord))),
       updated_at = now()
 WHERE ps.id = 'pricing_and_plans' AND jsonb_typeof(ps.data->'plans'->'tiers') = 'array';

-- ----------------------------------------------------------------------------
-- 5. SERVER-SIDE ENTITLEMENT GUARD
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_plan_entitlements() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  t public.tenants;
  tier jsonb;
  state text;
  cap int;
  used int;
  feature text;
  is_estimate boolean;
BEGIN
  -- Only end-user writes are policed (also inside SECURITY DEFINER RPCs, where
  -- the JWT role stays 'authenticated'). Backend / admins are never blocked.
  IF auth.role() IS DISTINCT FROM 'authenticated' OR public.is_super_admin() THEN
    RETURN NEW;
  END IF;

  -- Upserts of rows that already exist are edits, not new records.
  -- NOTE: each NEW.<column> must only be referenced inside its own table's
  -- branch — PL/pgSQL does not short-circuit `TG_TABLE_NAME = 'x' AND NEW.col`,
  -- so a shared condition fails with "record new has no field ..." and
  -- rejected every insert (see 20261126000002_fix_plan_entitlement_trigger).
  IF TG_TABLE_NAME = 'shops' THEN
    IF EXISTS (SELECT 1 FROM public.shops WHERE tenant_id = NEW.tenant_id AND shop_id = NEW.shop_id) THEN RETURN NEW; END IF;
  ELSIF TG_TABLE_NAME = 'products' THEN
    IF EXISTS (SELECT 1 FROM public.products WHERE tenant_id = NEW.tenant_id AND product_id = NEW.product_id) THEN RETURN NEW; END IF;
  ELSIF TG_TABLE_NAME = 'orders' THEN
    IF EXISTS (SELECT 1 FROM public.orders WHERE tenant_id = NEW.tenant_id AND order_id = NEW.order_id) THEN RETURN NEW; END IF;
  ELSIF TG_TABLE_NAME = 'invoices' THEN
    IF EXISTS (SELECT 1 FROM public.invoices WHERE tenant_id = NEW.tenant_id AND invoice_id = NEW.invoice_id) THEN RETURN NEW; END IF;
  END IF;

  state := public.tenant_access_state(NEW.tenant_id);
  IF state = 'suspended' THEN
    RAISE EXCEPTION 'ACCOUNT_SUSPENDED: This agency account is suspended. Contact SalesArmy support.';
  END IF;
  IF state = 'expired' THEN
    RAISE EXCEPTION 'PLAN_EXPIRED: Your plan has ended. The app is read-only until you renew from Plan & Pricing.';
  END IF;

  SELECT * INTO t FROM public.tenants WHERE tenant_id = NEW.tenant_id;
  tier := public.platform_plan_tier(t.plan_id);

  IF TG_TABLE_NAME = 'shops' THEN
    cap := public.plan_limit(tier, 'maxShops', COALESCE(t.max_shops, 0));
    IF cap > 0 THEN
      SELECT count(*) INTO used FROM public.shops WHERE tenant_id = NEW.tenant_id;
      IF used >= cap THEN
        RAISE EXCEPTION 'PLAN_LIMIT: Your plan allows % parties. Upgrade to add more.', cap;
      END IF;
    END IF;

  ELSIF TG_TABLE_NAME = 'products' THEN
    cap := public.plan_limit(tier, 'maxProducts', 0);
    IF cap > 0 THEN
      SELECT count(*) INTO used FROM public.products WHERE tenant_id = NEW.tenant_id;
      IF used >= cap THEN
        RAISE EXCEPTION 'PLAN_LIMIT: Your plan allows % products. Upgrade to add more.', cap;
      END IF;
    END IF;

  ELSIF TG_TABLE_NAME = 'orders' THEN
    IF NOT public.plan_has_feature(tier, 'order_taking') THEN
      RAISE EXCEPTION 'PLAN_FEATURE: Order taking is not included in your plan.';
    END IF;
    cap := public.plan_limit(tier, 'maxOrdersPerMonth', 0);
    IF cap > 0 THEN
      SELECT count(*) INTO used FROM public.orders
       WHERE tenant_id = NEW.tenant_id
         AND COALESCE(order_date, created_at) >= date_trunc('month', now())
         AND COALESCE(status, '') <> 'cancelled';
      IF used >= cap THEN
        RAISE EXCEPTION 'PLAN_LIMIT: Your plan allows % orders per month. Upgrade to take more orders.', cap;
      END IF;
    END IF;

  ELSIF TG_TABLE_NAME = 'invoices' THEN
    is_estimate := lower(COALESCE(NEW.invoice_type, '')) IN ('estimate', 'estimated', 'non_gst', 'kaccha');
    feature := CASE WHEN is_estimate THEN 'estimate_bills' ELSE 'invoicing' END;
    IF NOT public.plan_has_feature(tier, feature) THEN
      RAISE EXCEPTION 'PLAN_FEATURE: % is not included in your plan.',
        CASE WHEN is_estimate THEN 'Kaccha / estimate billing' ELSE 'GST tax invoicing' END;
    END IF;
  END IF;

  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS enforce_plan_entitlements ON public.shops;
CREATE TRIGGER enforce_plan_entitlements BEFORE INSERT ON public.shops
  FOR EACH ROW EXECUTE FUNCTION public.enforce_plan_entitlements();
DROP TRIGGER IF EXISTS enforce_plan_entitlements ON public.products;
CREATE TRIGGER enforce_plan_entitlements BEFORE INSERT ON public.products
  FOR EACH ROW EXECUTE FUNCTION public.enforce_plan_entitlements();
DROP TRIGGER IF EXISTS enforce_plan_entitlements ON public.orders;
CREATE TRIGGER enforce_plan_entitlements BEFORE INSERT ON public.orders
  FOR EACH ROW EXECUTE FUNCTION public.enforce_plan_entitlements();
DROP TRIGGER IF EXISTS enforce_plan_entitlements ON public.invoices;
CREATE TRIGGER enforce_plan_entitlements BEFORE INSERT ON public.invoices
  FOR EACH ROW EXECUTE FUNCTION public.enforce_plan_entitlements();

-- ----------------------------------------------------------------------------
-- 6. PER-ACCOUNT PRODUCT CATEGORIES & UNITS (platform_settings row
--    tenant_catalog_<tenant_id>): every member can read, owners / store
--    managers can write. Profile + GST rows keep their existing rule.
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS tenant_settings ON public.platform_settings;
CREATE POLICY tenant_settings ON public.platform_settings FOR ALL TO authenticated
USING (id IN ('tenant_profile_' || public.get_auth_tenant_id(),
              'gst_billing_' || public.get_auth_tenant_id(),
              'tenant_catalog_' || public.get_auth_tenant_id()))
WITH CHECK (
  (id IN ('tenant_profile_' || public.get_auth_tenant_id(), 'gst_billing_' || public.get_auth_tenant_id())
     AND public.get_auth_role() IN ('owner','distributor'))
  OR (id = 'tenant_catalog_' || public.get_auth_tenant_id()
     AND public.get_auth_role() IN ('owner','distributor','manager','store_manager'))
);

REVOKE ALL ON FUNCTION public.tenant_access_state(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.tenant_access_state(text) TO authenticated, service_role;
REVOKE ALL ON FUNCTION public.platform_plan_tier(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.platform_plan_tier(text) TO authenticated, service_role;
REVOKE ALL ON FUNCTION public.platform_general_settings() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.platform_general_settings() TO authenticated, service_role;

COMMIT;
-- <<< END MIGRATION: 20261124000000_plan_entitlements.sql

-- >>> BEGIN MIGRATION: 20261125000000_test_plan_activation.sql
-- ============================================================================
-- 20261125000000_test_plan_activation.sql
--
-- TESTING ONLY: lets an agency owner activate a paid plan from the app
-- WITHOUT payment, while no payment server (Razorpay via web-admin) is set up.
--
--   * Controlled by general_settings.allowTestPlanActivation (Web Admin →
--     Settings → "Allow test plan activation"). Turn it OFF before real
--     customers use the app; the RPC then refuses every call.
--   * The plan change happens server-side, so the database stays the single
--     source of truth (the app cannot write plan columns itself).
--   * Owner / distributor of their own agency only. Suspended or cancelled
--     agencies cannot reactivate themselves.
--
-- Requires 20261124000000_plan_entitlements.sql (platform_plan_tier,
-- plan_limit). Idempotent.
-- ============================================================================
BEGIN;

-- The switch is NOT turned on here (absent = OFF). Razorpay checkout runs on
-- the Supabase Edge Function "platform"; enable test activation only
-- temporarily from Web Admin → Settings when needed. Re-running this file
-- never re-enables it.

-- Governance guard: still blocks plan / status / limit writes from the app,
-- except inside the trusted RPC below (which sets a transaction-local flag).
CREATE OR REPLACE FUNCTION public.protect_tenant_governance() RETURNS trigger
LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  IF current_setting('salesarmy.trusted_plan_change', true) = 'on' THEN
    RETURN NEW;
  END IF;
  IF auth.role() = 'authenticated' AND NOT public.is_super_admin() AND
    (NEW.tenant_id, NEW.owner_uid, NEW.plan_id, NEW.subscription_status, NEW.subscription_end_date,
     NEW.is_active, NEW.max_users, NEW.max_shops)
    IS DISTINCT FROM
    (OLD.tenant_id, OLD.owner_uid, OLD.plan_id, OLD.subscription_status, OLD.subscription_end_date,
     OLD.is_active, OLD.max_users, OLD.max_shops)
  THEN
    RAISE EXCEPTION 'Subscription and ownership fields are server-managed';
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS protect_tenant_governance ON public.tenants;
CREATE TRIGGER protect_tenant_governance BEFORE UPDATE ON public.tenants
  FOR EACH ROW EXECUTE FUNCTION public.protect_tenant_governance();

CREATE OR REPLACE FUNCTION public.activate_plan_for_testing(p_plan text, p_yearly boolean DEFAULT false)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_tenant text := public.get_auth_tenant_id();
  v_settings jsonb;
  v_tier jsonb;
  v_row public.tenants;
  v_days int := CASE WHEN p_yearly THEN 365 ELSE 30 END;
  v_base timestamptz;
  v_expiry timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Sign in required';
  END IF;
  IF v_tenant IS NULL OR COALESCE(public.get_auth_role(), '') NOT IN ('owner', 'distributor') THEN
    RAISE EXCEPTION 'Only the agency owner can change the plan';
  END IF;

  SELECT data INTO v_settings FROM public.platform_settings WHERE id = 'general_settings';
  IF COALESCE((v_settings->>'allowTestPlanActivation')::boolean, false) IS NOT TRUE THEN
    RAISE EXCEPTION 'TEST_ACTIVATION_DISABLED: Online payment is not set up yet. Please contact SalesArmy to activate your plan.';
  END IF;

  v_tier := public.platform_plan_tier(p_plan);
  IF v_tier IS NULL THEN
    RAISE EXCEPTION 'Unknown plan "%"', p_plan;
  END IF;
  IF (v_tier->>'isActive') = 'false' THEN
    RAISE EXCEPTION 'This plan is not available';
  END IF;

  SELECT * INTO v_row FROM public.tenants WHERE tenant_id = v_tenant FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Agency not found';
  END IF;
  IF COALESCE(v_row.subscription_status, '') IN ('suspended', 'cancelled', 'paused') OR v_row.is_active IS FALSE THEN
    RAISE EXCEPTION 'This agency is suspended. Please contact SalesArmy support.';
  END IF;

  -- Extend from the current end date when renewing the same active plan.
  v_base := CASE
    WHEN v_row.plan_id = p_plan AND v_row.subscription_status = 'active'
         AND v_row.subscription_end_date IS NOT NULL AND v_row.subscription_end_date > now()
      THEN v_row.subscription_end_date
    ELSE now()
  END;
  v_expiry := v_base + make_interval(days => v_days);

  PERFORM set_config('salesarmy.trusted_plan_change', 'on', true);
  UPDATE public.tenants
     SET plan_id = p_plan,
         subscription_status = 'active',
         subscription_start_date = now(),
         subscription_end_date = v_expiry,
         is_active = true,
         max_users = public.plan_limit(v_tier, 'maxStaff', public.plan_limit(v_tier, 'maxUsers', 1)),
         max_shops = public.plan_limit(v_tier, 'maxShops', 200),
         updated_at = now()
   WHERE tenant_id = v_tenant;
  PERFORM set_config('salesarmy.trusted_plan_change', 'off', true);

  RETURN jsonb_build_object(
    'tenantId', v_tenant,
    'planId', p_plan,
    'status', 'active',
    'expiresAt', v_expiry,
    'testActivation', true
  );
END $$;

REVOKE ALL ON FUNCTION public.activate_plan_for_testing(text, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.activate_plan_for_testing(text, boolean) TO authenticated;

COMMIT;
-- <<< END MIGRATION: 20261125000000_test_plan_activation.sql

-- >>> BEGIN MIGRATION: 20261126000000_notifications_realtime.sql
-- ============================================================================
-- 20261126000000_notifications_realtime.sql
--
-- Admin broadcast messages (public.notifications) were never delivered live:
-- the table was not part of the supabase_realtime publication, so the app's
-- realtime subscription received nothing. Realtime still applies the
-- notification_read RLS policy per subscriber (own agency + broadcasts only).
--
-- Additive and idempotent.
-- ============================================================================
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'notifications'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
  END IF;
END $$;

-- Newest-first inbox loads per agency and for platform-wide broadcasts.
CREATE INDEX IF NOT EXISTS idx_notifications_tenant_created ON public.notifications (tenant_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_notifications_broadcast_created ON public.notifications (created_at DESC) WHERE is_broadcast;
-- <<< END MIGRATION: 20261126000000_notifications_realtime.sql

-- >>> BEGIN MIGRATION: 20261126000001_restore_plan_features.sql
-- ============================================================================
-- 20261126000001_restore_plan_features.sql
--
-- Bug fix: 20261124000000_plan_entitlements.sql upgraded stored plans to
-- capabilities v2 as (existing keys ∪ 10 legacy basics). Plans stored before
-- v2 had no capability keys, so EVERY plan — Enterprise included — ended up
-- with only the 10 basics and lost GST billing (invoicing), khata ledger,
-- GST reports, offline sync and all premium features.
--
-- This restores each standard plan's default capabilities (same lists as
-- DEFAULT_TIERS in apps/web-admin/api/catalog.mjs), keeping anything a plan
-- already has. It only touches plans whose feature list is EXACTLY the
-- broken 10-basics set, so re-running it never undoes an admin's later edit.
-- Idempotent.
-- ============================================================================
BEGIN;

CREATE OR REPLACE FUNCTION public.plan_default_features(p_plan text) RETURNS text[]
LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE lower(COALESCE(p_plan, ''))
    WHEN 'startup' THEN ARRAY['order_taking', 'estimate_bills', 'invoicing', 'sales_returns', 'collections', 'khata_ledger', 'purchases', 'expenses', 'visits', 'thermal_printer', 'reports', 'gst_reports', 'offline_sync', 'staff_management']
    WHEN 'grow' THEN ARRAY['order_taking', 'estimate_bills', 'invoicing', 'sales_returns', 'collections', 'khata_ledger', 'purchases', 'expenses', 'visits', 'thermal_printer', 'reports', 'gst_reports', 'offline_sync', 'staff_management', 'dynamic_upi_qr', 'live_tracking', 'van_stock', 'bulk_import', 'multi_branch', 'priority_support']
    WHEN 'enterprise' THEN ARRAY['order_taking', 'estimate_bills', 'invoicing', 'sales_returns', 'collections', 'khata_ledger', 'dynamic_upi_qr', 'purchases', 'expenses', 'visits', 'staff_management', 'thermal_printer', 'reports', 'gst_reports', 'offline_sync', 'bulk_import', 'live_tracking', 'van_stock', 'multi_van', 'multi_branch', 'custom_branding', 'custom_tax_slabs', 'admin_customization', 'audit_vault', 'priority_support', 'dedicated_manager']
    ELSE ARRAY[]::text[]
  END
$$;

UPDATE public.platform_settings ps
   SET data = jsonb_set(ps.data, '{plans,tiers}', (
         SELECT COALESCE(jsonb_agg(
           CASE
             WHEN (SELECT array_agg(f ORDER BY f) FROM jsonb_array_elements_text(COALESCE(tier->'allowedFeatures', '[]'::jsonb)) f)
                  = (SELECT array_agg(f ORDER BY f) FROM unnest(public.plan_legacy_features()) f)
              AND cardinality(public.plan_default_features(tier->>'id')) > 0
             THEN tier || jsonb_build_object('allowedFeatures', (
                    SELECT jsonb_agg(DISTINCT f ORDER BY f) FROM (
                      SELECT jsonb_array_elements_text(tier->'allowedFeatures') AS f
                      UNION SELECT unnest(public.plan_default_features(tier->>'id'))
                    ) x))
             ELSE tier
           END ORDER BY ord), '[]'::jsonb)
         FROM jsonb_array_elements(ps.data->'plans'->'tiers') WITH ORDINALITY AS e(tier, ord))),
       updated_at = now()
 WHERE ps.id = 'pricing_and_plans' AND jsonb_typeof(ps.data->'plans'->'tiers') = 'array';

COMMIT;
-- <<< END MIGRATION: 20261126000001_restore_plan_features.sql

-- >>> BEGIN MIGRATION: 20261126000002_fix_plan_entitlement_trigger.sql
-- ============================================================================
-- 20261126000002_fix_plan_entitlement_trigger.sql
--
-- Critical fix: enforce_plan_entitlements() (from 20261124000000) referenced
-- NEW.product_id / NEW.shop_id / ... in shared conditions. PL/pgSQL does not
-- short-circuit those, so EVERY end-user insert into shops, products, orders
-- and invoices failed with "record new has no field ...". The app kept the
-- records on the phone only, so reinstalling the app lost them.
-- Each table's checks now live in its own branch. Idempotent.
-- ============================================================================
BEGIN;

CREATE OR REPLACE FUNCTION public.enforce_plan_entitlements() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  t public.tenants;
  tier jsonb;
  state text;
  cap int;
  used int;
  feature text;
  is_estimate boolean;
BEGIN
  -- Only end-user writes are policed (also inside SECURITY DEFINER RPCs, where
  -- the JWT role stays 'authenticated'). Backend / admins are never blocked.
  IF auth.role() IS DISTINCT FROM 'authenticated' OR public.is_super_admin() THEN
    RETURN NEW;
  END IF;

  -- Upserts of rows that already exist are edits, not new records.
  -- NOTE: each NEW.<column> must only be referenced inside its own table's
  -- branch — PL/pgSQL does not short-circuit `TG_TABLE_NAME = 'x' AND NEW.col`,
  -- so a shared condition fails with "record new has no field ..." and
  -- rejected every insert (see 20261126000002_fix_plan_entitlement_trigger).
  IF TG_TABLE_NAME = 'shops' THEN
    IF EXISTS (SELECT 1 FROM public.shops WHERE tenant_id = NEW.tenant_id AND shop_id = NEW.shop_id) THEN RETURN NEW; END IF;
  ELSIF TG_TABLE_NAME = 'products' THEN
    IF EXISTS (SELECT 1 FROM public.products WHERE tenant_id = NEW.tenant_id AND product_id = NEW.product_id) THEN RETURN NEW; END IF;
  ELSIF TG_TABLE_NAME = 'orders' THEN
    IF EXISTS (SELECT 1 FROM public.orders WHERE tenant_id = NEW.tenant_id AND order_id = NEW.order_id) THEN RETURN NEW; END IF;
  ELSIF TG_TABLE_NAME = 'invoices' THEN
    IF EXISTS (SELECT 1 FROM public.invoices WHERE tenant_id = NEW.tenant_id AND invoice_id = NEW.invoice_id) THEN RETURN NEW; END IF;
  END IF;

  state := public.tenant_access_state(NEW.tenant_id);
  IF state = 'suspended' THEN
    RAISE EXCEPTION 'ACCOUNT_SUSPENDED: This agency account is suspended. Contact SalesArmy support.';
  END IF;
  IF state = 'expired' THEN
    RAISE EXCEPTION 'PLAN_EXPIRED: Your plan has ended. The app is read-only until you renew from Plan & Pricing.';
  END IF;

  SELECT * INTO t FROM public.tenants WHERE tenant_id = NEW.tenant_id;
  tier := public.platform_plan_tier(t.plan_id);

  IF TG_TABLE_NAME = 'shops' THEN
    cap := public.plan_limit(tier, 'maxShops', COALESCE(t.max_shops, 0));
    IF cap > 0 THEN
      SELECT count(*) INTO used FROM public.shops WHERE tenant_id = NEW.tenant_id;
      IF used >= cap THEN
        RAISE EXCEPTION 'PLAN_LIMIT: Your plan allows % parties. Upgrade to add more.', cap;
      END IF;
    END IF;

  ELSIF TG_TABLE_NAME = 'products' THEN
    cap := public.plan_limit(tier, 'maxProducts', 0);
    IF cap > 0 THEN
      SELECT count(*) INTO used FROM public.products WHERE tenant_id = NEW.tenant_id;
      IF used >= cap THEN
        RAISE EXCEPTION 'PLAN_LIMIT: Your plan allows % products. Upgrade to add more.', cap;
      END IF;
    END IF;

  ELSIF TG_TABLE_NAME = 'orders' THEN
    IF NOT public.plan_has_feature(tier, 'order_taking') THEN
      RAISE EXCEPTION 'PLAN_FEATURE: Order taking is not included in your plan.';
    END IF;
    cap := public.plan_limit(tier, 'maxOrdersPerMonth', 0);
    IF cap > 0 THEN
      SELECT count(*) INTO used FROM public.orders
       WHERE tenant_id = NEW.tenant_id
         AND COALESCE(order_date, created_at) >= date_trunc('month', now())
         AND COALESCE(status, '') <> 'cancelled';
      IF used >= cap THEN
        RAISE EXCEPTION 'PLAN_LIMIT: Your plan allows % orders per month. Upgrade to take more orders.', cap;
      END IF;
    END IF;

  ELSIF TG_TABLE_NAME = 'invoices' THEN
    is_estimate := lower(COALESCE(NEW.invoice_type, '')) IN ('estimate', 'estimated', 'non_gst', 'kaccha');
    feature := CASE WHEN is_estimate THEN 'estimate_bills' ELSE 'invoicing' END;
    IF NOT public.plan_has_feature(tier, feature) THEN
      RAISE EXCEPTION 'PLAN_FEATURE: % is not included in your plan.',
        CASE WHEN is_estimate THEN 'Kaccha / estimate billing' ELSE 'GST tax invoicing' END;
    END IF;
  END IF;

  RETURN NEW;
END $$;

COMMIT;
-- <<< END MIGRATION: 20261126000002_fix_plan_entitlement_trigger.sql

-- >>> BEGIN MIGRATION: 20261127000000_tenant_user_code.sql
-- ============================================================================
-- 20261127000000_tenant_user_code.sql
--
-- Short, human-friendly Unique User ID per agency: SA-USR-1001, SA-USR-1002 ...
-- Shown identically in the mobile app (Profile → User ID) and the Web Admin
-- (Agencies + Users lists). tenant_id stays the internal key; user_code is
-- display/search only. Every new agency gets one automatically (column
-- default), existing agencies are backfilled oldest-first. Idempotent.
-- ============================================================================
BEGIN;

CREATE SEQUENCE IF NOT EXISTS public.tenant_user_code_seq START WITH 1001;

ALTER TABLE public.tenants ADD COLUMN IF NOT EXISTS user_code text;

-- Backfill existing agencies in signup order (only those still missing a code).
DO $$
DECLARE r record;
BEGIN
  FOR r IN SELECT tenant_id FROM public.tenants WHERE user_code IS NULL ORDER BY created_at NULLS LAST, tenant_id LOOP
    UPDATE public.tenants
       SET user_code = 'SA-USR-' || lpad(nextval('public.tenant_user_code_seq')::text, 4, '0')
     WHERE tenant_id = r.tenant_id;
  END LOOP;
END $$;

ALTER TABLE public.tenants
  ALTER COLUMN user_code SET DEFAULT 'SA-USR-' || lpad(nextval('public.tenant_user_code_seq')::text, 4, '0'),
  ALTER COLUMN user_code SET NOT NULL;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'tenants_user_code_key') THEN
    ALTER TABLE public.tenants ADD CONSTRAINT tenants_user_code_key UNIQUE (user_code);
  END IF;
END $$;

-- The code is assigned by the database and never changed by clients.
CREATE OR REPLACE FUNCTION public.protect_tenant_user_code() RETURNS trigger
LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  IF NEW.user_code IS DISTINCT FROM OLD.user_code AND auth.role() = 'authenticated' THEN
    NEW.user_code := OLD.user_code;
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_protect_tenant_user_code ON public.tenants;
CREATE TRIGGER trg_protect_tenant_user_code
  BEFORE UPDATE OF user_code ON public.tenants
  FOR EACH ROW EXECUTE FUNCTION public.protect_tenant_user_code();

COMMIT;
-- <<< END MIGRATION: 20261127000000_tenant_user_code.sql
