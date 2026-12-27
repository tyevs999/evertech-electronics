-- Evertech Electronics operational and accounting schema.
-- Target: PostgreSQL 13+. Monetary values use fixed-precision decimals.
-- This file defines structure only; application code must enforce permissions,
-- balance posted journal entries, and calculate jurisdiction-specific payroll
-- and tax obligations.

CREATE SCHEMA IF NOT EXISTS evertech;
SET search_path TO evertech, public;

CREATE TABLE company_profile (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    legal_name text NOT NULL,
    display_name text NOT NULL,
    email text,
    phone text,
    base_currency char(3) NOT NULL DEFAULT 'CAD',
    address_line1 text,
    address_line2 text,
    locality text,
    province_code char(2) NOT NULL DEFAULT 'BC',
    postal_code text,
    country_code char(2) NOT NULL DEFAULT 'CA',
    fiscal_year_start_month smallint NOT NULL DEFAULT 1
        CHECK (fiscal_year_start_month BETWEEN 1 AND 12),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE product_categories (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    parent_id uuid REFERENCES product_categories(id),
    name text NOT NULL UNIQUE,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE products (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id uuid REFERENCES product_categories(id),
    name text NOT NULL,
    description text,
    active boolean NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE product_variants (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id uuid NOT NULL REFERENCES products(id),
    sku text NOT NULL UNIQUE,
    variant_name text,
    barcode text UNIQUE,
    unit_price numeric(12, 2) NOT NULL CHECK (unit_price >= 0),
    unit_cost numeric(12, 4) CHECK (unit_cost >= 0),
    tax_category_code text NOT NULL DEFAULT 'standard',
    currency char(3) NOT NULL DEFAULT 'CAD',
    active boolean NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE product_images (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    variant_id uuid NOT NULL REFERENCES product_variants(id),
    image_url text NOT NULL,
    alt_text text NOT NULL,
    caption text,
    image_type text NOT NULL DEFAULT 'photo' CHECK (image_type IN (
        'photo', 'detail', 'in_use', 'diagram', 'packaging'
    )),
    creator text,
    source_url text,
    license_name text,
    license_url text,
    display_order integer NOT NULL DEFAULT 0 CHECK (display_order >= 0),
    is_primary boolean NOT NULL DEFAULT false,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (variant_id, display_order)
);

CREATE UNIQUE INDEX product_images_one_primary_per_variant
    ON product_images (variant_id) WHERE is_primary;

CREATE TABLE customers (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    email text,
    phone text,
    first_name text,
    last_name text,
    company_name text,
    tax_exempt boolean NOT NULL DEFAULT false,
    tax_exemption_reference text,
    marketing_opt_in boolean NOT NULL DEFAULT false,
    created_at timestamptz NOT NULL DEFAULT now(),
    CHECK (first_name IS NOT NULL OR company_name IS NOT NULL)
);

CREATE UNIQUE INDEX customers_email_unique_ci
    ON customers (lower(email)) WHERE email IS NOT NULL;

CREATE TABLE customer_addresses (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    customer_id uuid NOT NULL REFERENCES customers(id),
    address_type text NOT NULL CHECK (address_type IN ('billing', 'shipping')),
    recipient_name text,
    line1 text NOT NULL,
    line2 text,
    locality text NOT NULL,
    region text,
    postal_code text,
    country_code char(2) NOT NULL,
    is_default boolean NOT NULL DEFAULT false,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE vendors (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL,
    email text,
    phone text,
    website text,
    payment_terms_days integer NOT NULL DEFAULT 0 CHECK (payment_terms_days >= 0),
    active boolean NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE vendor_products (
    vendor_id uuid NOT NULL REFERENCES vendors(id),
    variant_id uuid NOT NULL REFERENCES product_variants(id),
    vendor_sku text,
    unit_cost numeric(12, 4) NOT NULL CHECK (unit_cost >= 0),
    currency char(3) NOT NULL DEFAULT 'CAD',
    lead_time_days integer CHECK (lead_time_days >= 0),
    is_preferred boolean NOT NULL DEFAULT false,
    PRIMARY KEY (vendor_id, variant_id)
);

CREATE TABLE inventory_locations (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL UNIQUE,
    address_text text,
    active boolean NOT NULL DEFAULT true
);

-- Append-only stock ledger. Positive deltas add stock; negative deltas remove it.
CREATE TABLE inventory_movements (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    variant_id uuid NOT NULL REFERENCES product_variants(id),
    location_id uuid NOT NULL REFERENCES inventory_locations(id),
    quantity_delta numeric(14, 3) NOT NULL CHECK (quantity_delta <> 0),
    movement_type text NOT NULL CHECK (movement_type IN (
        'receipt', 'sale', 'return', 'adjustment', 'transfer_in', 'transfer_out'
    )),
    unit_cost numeric(12, 4) CHECK (unit_cost >= 0),
    reference_type text,
    reference_id uuid,
    note text,
    occurred_at timestamptz NOT NULL DEFAULT now(),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX inventory_movements_balance_idx
    ON inventory_movements (variant_id, location_id, occurred_at);

CREATE TABLE sales_orders (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    order_number text NOT NULL UNIQUE,
    customer_id uuid REFERENCES customers(id),
    status text NOT NULL DEFAULT 'pending' CHECK (status IN (
        'pending', 'confirmed', 'partially_fulfilled', 'fulfilled',
        'cancelled', 'refunded'
    )),
    currency char(3) NOT NULL DEFAULT 'CAD',
    billing_address_snapshot jsonb NOT NULL,
    shipping_address_snapshot jsonb NOT NULL,
    subtotal numeric(12, 2) NOT NULL CHECK (subtotal >= 0),
    discount_total numeric(12, 2) NOT NULL DEFAULT 0 CHECK (discount_total >= 0),
    tax_total numeric(12, 2) NOT NULL DEFAULT 0 CHECK (tax_total >= 0),
    shipping_total numeric(12, 2) NOT NULL DEFAULT 0 CHECK (shipping_total >= 0),
    grand_total numeric(12, 2) NOT NULL CHECK (grand_total >= 0),
    customer_note text,
    placed_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE sales_order_lines (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id uuid NOT NULL REFERENCES sales_orders(id),
    variant_id uuid REFERENCES product_variants(id),
    sku_snapshot text NOT NULL,
    product_name_snapshot text NOT NULL,
    quantity numeric(12, 3) NOT NULL CHECK (quantity > 0),
    unit_price numeric(12, 2) NOT NULL CHECK (unit_price >= 0),
    discount_amount numeric(12, 2) NOT NULL DEFAULT 0 CHECK (discount_amount >= 0),
    tax_amount numeric(12, 2) NOT NULL DEFAULT 0 CHECK (tax_amount >= 0),
    line_total numeric(12, 2) NOT NULL CHECK (line_total >= 0)
);

CREATE TABLE sales_invoices (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    invoice_number text NOT NULL UNIQUE,
    order_id uuid REFERENCES sales_orders(id),
    customer_id uuid REFERENCES customers(id),
    status text NOT NULL DEFAULT 'draft' CHECK (status IN (
        'draft', 'issued', 'partially_paid', 'paid', 'void', 'credited'
    )),
    currency char(3) NOT NULL DEFAULT 'CAD',
    issued_on date,
    due_on date,
    subtotal numeric(12, 2) NOT NULL CHECK (subtotal >= 0),
    tax_total numeric(12, 2) NOT NULL DEFAULT 0 CHECK (tax_total >= 0),
    total numeric(12, 2) NOT NULL CHECK (total >= 0),
    journal_entry_id uuid,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE sales_invoice_lines (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    invoice_id uuid NOT NULL REFERENCES sales_invoices(id),
    variant_id uuid REFERENCES product_variants(id),
    description text NOT NULL,
    quantity numeric(12, 3) NOT NULL CHECK (quantity > 0),
    unit_price numeric(12, 2) NOT NULL CHECK (unit_price >= 0),
    line_total numeric(12, 2) NOT NULL CHECK (line_total >= 0)
);

CREATE TABLE payments (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id uuid REFERENCES sales_orders(id),
    invoice_id uuid REFERENCES sales_invoices(id),
    provider text NOT NULL,
    provider_reference text,
    status text NOT NULL CHECK (status IN (
        'pending', 'authorized', 'captured', 'failed', 'cancelled', 'partially_refunded', 'refunded'
    )),
    amount numeric(12, 2) NOT NULL CHECK (amount > 0),
    currency char(3) NOT NULL DEFAULT 'CAD',
    paid_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    CHECK (order_id IS NOT NULL OR invoice_id IS NOT NULL)
);

CREATE TABLE refunds (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_id uuid NOT NULL REFERENCES payments(id),
    provider_reference text,
    status text NOT NULL CHECK (status IN ('pending', 'succeeded', 'failed')),
    amount numeric(12, 2) NOT NULL CHECK (amount > 0),
    reason text,
    refunded_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE shipments (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id uuid NOT NULL REFERENCES sales_orders(id),
    status text NOT NULL DEFAULT 'pending' CHECK (status IN (
        'pending', 'packed', 'shipped', 'delivered', 'returned', 'cancelled'
    )),
    carrier text,
    tracking_number text,
    shipped_at timestamptz,
    delivered_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE shipment_lines (
    shipment_id uuid NOT NULL REFERENCES shipments(id),
    order_line_id uuid NOT NULL REFERENCES sales_order_lines(id),
    quantity numeric(12, 3) NOT NULL CHECK (quantity > 0),
    PRIMARY KEY (shipment_id, order_line_id)
);

CREATE TABLE purchase_orders (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    purchase_order_number text NOT NULL UNIQUE,
    vendor_id uuid NOT NULL REFERENCES vendors(id),
    status text NOT NULL DEFAULT 'draft' CHECK (status IN (
        'draft', 'sent', 'partially_received', 'received', 'cancelled'
    )),
    currency char(3) NOT NULL DEFAULT 'CAD',
    ordered_on date NOT NULL DEFAULT current_date,
    expected_on date,
    total numeric(12, 2) NOT NULL DEFAULT 0 CHECK (total >= 0),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE purchase_order_lines (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    purchase_order_id uuid NOT NULL REFERENCES purchase_orders(id),
    variant_id uuid NOT NULL REFERENCES product_variants(id),
    quantity_ordered numeric(12, 3) NOT NULL CHECK (quantity_ordered > 0),
    quantity_received numeric(12, 3) NOT NULL DEFAULT 0 CHECK (quantity_received >= 0),
    unit_cost numeric(12, 4) NOT NULL CHECK (unit_cost >= 0),
    CHECK (quantity_received <= quantity_ordered)
);

CREATE TABLE vendor_bills (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    vendor_id uuid NOT NULL REFERENCES vendors(id),
    purchase_order_id uuid REFERENCES purchase_orders(id),
    vendor_invoice_number text NOT NULL,
    status text NOT NULL DEFAULT 'unpaid' CHECK (status IN (
        'draft', 'unpaid', 'partially_paid', 'paid', 'void'
    )),
    currency char(3) NOT NULL DEFAULT 'CAD',
    bill_date date NOT NULL,
    due_date date,
    subtotal numeric(12, 2) NOT NULL CHECK (subtotal >= 0),
    tax_total numeric(12, 2) NOT NULL DEFAULT 0 CHECK (tax_total >= 0),
    total numeric(12, 2) NOT NULL CHECK (total >= 0),
    journal_entry_id uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (vendor_id, vendor_invoice_number)
);

CREATE TABLE vendor_bill_lines (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    bill_id uuid NOT NULL REFERENCES vendor_bills(id),
    variant_id uuid REFERENCES product_variants(id),
    description text NOT NULL,
    quantity numeric(12, 3) NOT NULL DEFAULT 1 CHECK (quantity > 0),
    unit_cost numeric(12, 4) NOT NULL CHECK (unit_cost >= 0),
    line_total numeric(12, 2) NOT NULL CHECK (line_total >= 0)
);

CREATE TABLE vendor_bill_payments (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    bill_id uuid NOT NULL REFERENCES vendor_bills(id),
    amount numeric(12, 2) NOT NULL CHECK (amount > 0),
    currency char(3) NOT NULL DEFAULT 'CAD',
    payment_reference text,
    paid_on date NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE tax_jurisdictions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL,
    country_code char(2) NOT NULL,
    region_code text,
    local_code text,
    tax_authority text,
    UNIQUE (country_code, region_code, local_code)
);

CREATE TABLE tax_rates (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_id uuid NOT NULL REFERENCES tax_jurisdictions(id),
    tax_name text NOT NULL,
    tax_code text NOT NULL,
    tax_type text NOT NULL CHECK (tax_type IN (
        'gst', 'hst', 'pst', 'qst', 'other'
    )),
    rate numeric(9, 6) NOT NULL CHECK (rate >= 0 AND rate <= 1),
    valid_from date NOT NULL,
    valid_until date,
    inclusive boolean NOT NULL DEFAULT false,
    CHECK (valid_until IS NULL OR valid_until >= valid_from),
    UNIQUE (jurisdiction_id, tax_code, valid_from)
);

CREATE TABLE tax_registrations (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_id uuid NOT NULL REFERENCES tax_jurisdictions(id),
    program_code text NOT NULL,
    registration_number_ciphertext bytea NOT NULL,
    active boolean NOT NULL DEFAULT true,
    UNIQUE (jurisdiction_id, program_code)
);

CREATE TABLE invoice_line_taxes (
    invoice_line_id uuid NOT NULL REFERENCES sales_invoice_lines(id),
    tax_rate_id uuid REFERENCES tax_rates(id),
    tax_name_snapshot text NOT NULL,
    rate_snapshot numeric(9, 6) NOT NULL CHECK (rate_snapshot >= 0 AND rate_snapshot <= 1),
    taxable_amount numeric(12, 2) NOT NULL CHECK (taxable_amount >= 0),
    tax_amount numeric(12, 2) NOT NULL CHECK (tax_amount >= 0),
    PRIMARY KEY (invoice_line_id, tax_name_snapshot)
);

CREATE TABLE tax_filings (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_id uuid NOT NULL REFERENCES tax_jurisdictions(id),
    filing_type text NOT NULL,
    period_start date NOT NULL,
    period_end date NOT NULL,
    status text NOT NULL DEFAULT 'open' CHECK (status IN (
        'open', 'prepared', 'filed', 'paid', 'amended'
    )),
    filing_reference text,
    payment_due_on date,
    taxable_sales numeric(14, 2) NOT NULL DEFAULT 0,
    tax_collected numeric(14, 2) NOT NULL DEFAULT 0,
    tax_due numeric(14, 2) NOT NULL DEFAULT 0,
    amount_paid numeric(14, 2) NOT NULL DEFAULT 0 CHECK (amount_paid >= 0),
    paid_at timestamptz,
    filed_at timestamptz,
    payment_reference text,
    CHECK (period_end >= period_start),
    UNIQUE (jurisdiction_id, filing_type, period_start, period_end)
);

CREATE TABLE chart_of_accounts (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    account_number text NOT NULL UNIQUE,
    name text NOT NULL,
    account_type text NOT NULL CHECK (account_type IN (
        'asset', 'liability', 'equity', 'revenue', 'expense'
    )),
    parent_id uuid REFERENCES chart_of_accounts(id),
    currency char(3),
    active boolean NOT NULL DEFAULT true
);

CREATE TABLE accounting_periods (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL UNIQUE,
    starts_on date NOT NULL,
    ends_on date NOT NULL,
    status text NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'closed')),
    CHECK (ends_on >= starts_on)
);

CREATE TABLE journal_entries (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    entry_number text NOT NULL UNIQUE,
    period_id uuid NOT NULL REFERENCES accounting_periods(id),
    entry_date date NOT NULL,
    description text NOT NULL,
    source_type text,
    source_id uuid,
    status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'posted', 'reversed')),
    reverses_entry_id uuid REFERENCES journal_entries(id),
    created_at timestamptz NOT NULL DEFAULT now(),
    posted_at timestamptz
);

CREATE TABLE journal_lines (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    journal_entry_id uuid NOT NULL REFERENCES journal_entries(id),
    account_id uuid NOT NULL REFERENCES chart_of_accounts(id),
    description text,
    debit numeric(14, 2) NOT NULL DEFAULT 0 CHECK (debit >= 0),
    credit numeric(14, 2) NOT NULL DEFAULT 0 CHECK (credit >= 0),
    currency char(3) NOT NULL DEFAULT 'CAD',
    CHECK ((debit > 0 AND credit = 0) OR (credit > 0 AND debit = 0))
);

CREATE INDEX journal_lines_account_idx ON journal_lines (account_id);
CREATE INDEX journal_entries_date_idx ON journal_entries (entry_date, status);

ALTER TABLE sales_invoices
    ADD CONSTRAINT sales_invoices_journal_entry_fk
    FOREIGN KEY (journal_entry_id) REFERENCES journal_entries(id);

ALTER TABLE vendor_bills
    ADD CONSTRAINT vendor_bills_journal_entry_fk
    FOREIGN KEY (journal_entry_id) REFERENCES journal_entries(id);

CREATE TABLE expenses (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    vendor_id uuid REFERENCES vendors(id),
    expense_account_id uuid NOT NULL REFERENCES chart_of_accounts(id),
    journal_entry_id uuid REFERENCES journal_entries(id),
    description text NOT NULL,
    incurred_on date NOT NULL,
    amount numeric(12, 2) NOT NULL CHECK (amount > 0),
    currency char(3) NOT NULL DEFAULT 'CAD',
    tax_amount numeric(12, 2) NOT NULL DEFAULT 0 CHECK (tax_amount >= 0),
    receipt_reference text,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE employees (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    employee_number text NOT NULL UNIQUE,
    first_name text NOT NULL,
    last_name text NOT NULL,
    work_email text UNIQUE,
    hire_date date NOT NULL,
    termination_date date,
    province_of_employment char(2) NOT NULL DEFAULT 'BC',
    employment_status text NOT NULL DEFAULT 'active' CHECK (employment_status IN (
        'active', 'leave', 'terminated'
    )),
    pay_frequency text NOT NULL CHECK (pay_frequency IN (
        'weekly', 'biweekly', 'semimonthly', 'monthly'
    )),
    currency char(3) NOT NULL DEFAULT 'CAD',
    created_at timestamptz NOT NULL DEFAULT now(),
    CHECK (termination_date IS NULL OR termination_date >= hire_date)
);

CREATE TABLE payroll_runs (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    run_number text NOT NULL UNIQUE,
    period_start date NOT NULL,
    period_end date NOT NULL,
    payment_date date NOT NULL,
    status text NOT NULL DEFAULT 'draft' CHECK (status IN (
        'draft', 'approved', 'paid', 'void'
    )),
    currency char(3) NOT NULL DEFAULT 'CAD',
    journal_entry_id uuid REFERENCES journal_entries(id),
    created_at timestamptz NOT NULL DEFAULT now(),
    CHECK (period_end >= period_start)
);

CREATE TABLE payroll_run_lines (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    payroll_run_id uuid NOT NULL REFERENCES payroll_runs(id),
    employee_id uuid NOT NULL REFERENCES employees(id),
    gross_pay numeric(12, 2) NOT NULL CHECK (gross_pay >= 0),
    employee_withholding numeric(12, 2) NOT NULL DEFAULT 0 CHECK (employee_withholding >= 0),
    other_deductions numeric(12, 2) NOT NULL DEFAULT 0 CHECK (other_deductions >= 0),
    employer_taxes numeric(12, 2) NOT NULL DEFAULT 0 CHECK (employer_taxes >= 0),
    net_pay numeric(12, 2) NOT NULL CHECK (net_pay >= 0),
    UNIQUE (payroll_run_id, employee_id),
    CHECK (net_pay = gross_pay - employee_withholding - other_deductions)
);

CREATE TABLE payroll_line_items (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    payroll_run_line_id uuid NOT NULL REFERENCES payroll_run_lines(id),
    item_type text NOT NULL CHECK (item_type IN (
        'earning', 'employee_tax', 'deduction', 'employer_tax'
    )),
    description text NOT NULL,
    amount numeric(12, 2) NOT NULL CHECK (amount >= 0),
    tax_code text,
    account_id uuid REFERENCES chart_of_accounts(id)
);

CREATE TABLE payroll_disbursements (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    payroll_run_line_id uuid NOT NULL REFERENCES payroll_run_lines(id),
    amount numeric(12, 2) NOT NULL CHECK (amount > 0),
    payment_reference text,
    paid_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE payroll_remittances (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    payroll_run_id uuid REFERENCES payroll_runs(id),
    authority text NOT NULL CHECK (authority IN ('CRA', 'BC', 'other')),
    program text NOT NULL,
    period_start date NOT NULL,
    period_end date NOT NULL,
    due_on date,
    amount numeric(12, 2) NOT NULL CHECK (amount >= 0),
    status text NOT NULL DEFAULT 'due' CHECK (status IN ('due', 'paid', 'adjusted')),
    payment_reference text,
    paid_at timestamptz,
    CHECK (period_end >= period_start)
);

CREATE INDEX sales_orders_customer_date_idx ON sales_orders (customer_id, placed_at);
CREATE INDEX sales_invoices_customer_status_idx ON sales_invoices (customer_id, status);
CREATE INDEX vendor_bills_due_idx ON vendor_bills (due_date, status);
CREATE INDEX payroll_runs_period_idx ON payroll_runs (period_start, period_end);

-- Each mutation writes a full row snapshot so prior values survive updates and deletes.
CREATE TABLE record_versions (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    schema_name text NOT NULL,
    table_name text NOT NULL,
    record_key jsonb NOT NULL,
    operation text NOT NULL CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE')),
    row_data jsonb NOT NULL,
    changed_by text NOT NULL,
    changed_at timestamptz NOT NULL DEFAULT clock_timestamp()
);

CREATE INDEX record_versions_lookup_idx
    ON record_versions (schema_name, table_name, record_key, id DESC);

REVOKE UPDATE, DELETE, TRUNCATE ON evertech.record_versions FROM PUBLIC;

CREATE FUNCTION capture_record_version()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, evertech
AS $$
DECLARE
    row_snapshot jsonb;
    row_key jsonb := '{}'::jsonb;
    key_column text;
    actor text;
BEGIN
    IF TG_OP = 'DELETE' THEN
        row_snapshot := to_jsonb(OLD);
    ELSE
        row_snapshot := to_jsonb(NEW);
    END IF;

    FOREACH key_column IN ARRAY TG_ARGV LOOP
        row_key := row_key || jsonb_build_object(key_column, row_snapshot -> key_column);
    END LOOP;

    actor := COALESCE(NULLIF(current_setting('app.actor_id', true), ''), current_user);
    INSERT INTO evertech.record_versions (
        schema_name, table_name, record_key, operation, row_data, changed_by
    ) VALUES (
        TG_TABLE_SCHEMA, TG_TABLE_NAME, row_key, TG_OP, row_snapshot, actor
    );

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION evertech.capture_record_version() FROM PUBLIC;

-- Install row-version triggers on every application table with a primary key.
DO $$
DECLARE
    target_table record;
    primary_key_columns text[];
    trigger_arguments text;
BEGIN
    FOR target_table IN
        SELECT c.oid AS table_oid, c.relname AS table_name
        FROM pg_class AS c
        JOIN pg_namespace AS n ON n.oid = c.relnamespace
        WHERE n.nspname = 'evertech'
          AND c.relkind = 'r'
          AND c.relname <> 'record_versions'
    LOOP
        SELECT array_agg(a.attname ORDER BY key_column.ordinality)
        INTO primary_key_columns
        FROM pg_constraint AS pk
        CROSS JOIN LATERAL unnest(pk.conkey) WITH ORDINALITY
            AS key_column(attnum, ordinality)
        JOIN pg_attribute AS a
          ON a.attrelid = pk.conrelid
         AND a.attnum = key_column.attnum
        WHERE pk.conrelid = target_table.table_oid
          AND pk.contype = 'p';

        IF primary_key_columns IS NULL THEN
            RAISE EXCEPTION 'Cannot enable row versioning on %.% without a primary key',
                'evertech', target_table.table_name;
        END IF;

        SELECT string_agg(format('%L', column_name), ', ' ORDER BY ordinal)
        INTO trigger_arguments
        FROM unnest(primary_key_columns) WITH ORDINALITY
            AS key_part(column_name, ordinal);

        EXECUTE format(
            'CREATE TRIGGER %I AFTER INSERT OR UPDATE OR DELETE ON %I.%I '
            'FOR EACH ROW EXECUTE FUNCTION evertech.capture_record_version(%s)',
            'capture_record_version', 'evertech', target_table.table_name, trigger_arguments
        );
    END LOOP;
END;
$$;
