# Evertech Electronics

A responsive, dependency-free storefront prototype for maker boards, single-board
computers, and responsible security-lab learning gear.

## Run locally

Open `index.html` in a browser, or serve this directory with any static file
server. Product filtering, search, sorting, and the sample shopping bag run
entirely in the browser. The storefront now has 40 sample SKUs and detailed
product dialogs with specifications, package notes, build ideas, compatibility
guidance, and three representative gallery images per product. The gallery
photos are illustrative stock imagery, not exact supplier product photography.
Checkout is intentionally disabled; this project does not collect payments or
orders.

## Before launch

The included products and prices are sample content, not live inventory or
quotes. Verify exact models, availability, pricing, shipping, product claims,
and applicable legal requirements before publishing a real store. Add an
approved payment provider, order handling, privacy disclosures, returns policy,
and customer support details before accepting orders.

## Database foundation

[`database-schema.sql`](./database-schema.sql) is a PostgreSQL 13+ starting
schema for a business based on Vancouver Island, British Columbia. It defaults
the company address to Canada/BC and the operating currency to CAD, and covers
catalog and inventory, vendors and purchasing, customers and sales, invoices
and payments, multi-image product media with attribution/license metadata, tax
records, expenses, double-entry bookkeeping, and payroll.
It is not connected to this static prototype; the shopping bag remains
browser-only and checkout remains disabled.

## Production feature roadmap

The current site is still a static prototype. The next steps, in dependency
order, are:

1. Connect the catalog and `product_images` gallery to PostgreSQL; add a
   protected admin workflow for verified products, supplier-approved photos,
   SKUs, pricing, and stock.
2. Add hosted payment checkout, idempotent payment webhooks, order confirmation,
   shipping selection, cancellations, refunds, and fulfillment status.
3. Connect inventory movements to sales, receiving, purchase orders, returns,
   and low-stock alerts; add customer order history and support workflows.
4. Configure Canadian tax by place of supply and product class, and verify
   GST/PST registration, invoice presentation, and filing behavior with a
   qualified professional.
5. Integrate bookkeeping and Canadian payroll providers; do not calculate
   statutory tax, CPP, or EI obligations in the storefront.
6. Add automated browser/API tests, role-based access, backups and restore
   drills, monitoring, privacy retention controls, and an operational runbook.

Configure separate Canada Revenue Agency GST and B.C. PST jurisdictions and
effective-dated rates in `tax_jurisdictions` and `tax_rates`; determine tax by
place of supply and product taxability rather than applying one rate to every
order. B.C. PST is generally 7% on taxable goods, with exceptions. See the
[CRA GST/HST rate and place-of-supply guidance](https://www.canada.ca/en/revenue-agency/services/tax/businesses/topics/gst-hst-businesses/charge-collect-which-rate.html)
and the [B.C. PST guidance](https://www2.gov.bc.ca/gov/content/taxes/sales-taxes/pst).
Payroll records support tracking calculated deductions and remittances; they do
not calculate Canadian income tax, CPP, EI, or B.C. employer health tax.

Every insert, update, and delete on the schema's application tables records a
full row snapshot in `record_versions`; no automatic history purge is included.
Set the trusted session variable `app.actor_id` for each authenticated
application transaction so the version history can identify the actor. Run the
application under a non-owner database role and do not grant it update, delete,
or truncate access to `record_versions`. Snapshots can contain personal and
payroll data, so restrict access and define a retention/deletion process that
meets applicable privacy and recordkeeping requirements.

Before using it for live operations, have a qualified accountant and
payroll/tax professional review the chart of accounts, registrations, filing
periods, and local rules. Implement access controls, audit trails, backups,
retention rules, and transactional posting. Do not store payment-card data or
unencrypted employee tax/bank details in this database. Application code must
also ensure posted journal entries balance and that invoice, order, inventory,
and payroll totals reconcile; those cross-row rules cannot be guaranteed by
these basic table constraints alone.
Encrypt tax-registration values before storing them in `tax_registrations`;
manage encryption keys outside the database.

Security-lab products are presented for education and testing devices or systems
with explicit authorization. The storefront does not provide operational
instructions for unauthorized access.

## Merchandising references

The store's category mix and concise product-card approach are inspired by
maker and electronics retailers. These are references, not copied product
descriptions:

- [Adafruit](https://www.adafruit.com/)
- [SparkFun](https://www.sparkfun.com/)
- [Raspberry Pi](https://www.raspberrypi.com/products/)
- [Arduino](https://store.arduino.cc/)
- [Flipper Zero](https://shop.flipperzero.one/)
