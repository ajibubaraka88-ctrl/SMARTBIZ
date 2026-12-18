# SmartBiz — Stage 4: Sales Management

This package extends the supplied SmartBiz Stage 3 Products & Inventory application. It preserves the existing login, business workspaces, product catalogue, stock adjustments and stock movement history.

## Stage 4 features
- Record a sale for one product at a time.
- Optional customer name and sale notes.
- Payment method labels: cash, mobile money, bank transfer or credit.
- Sale total calculation.
- Automatic stock deduction after a successful sale.
- Sales history and recorded-sales/revenue summary.
- Sale item snapshots of product name, unit cost and selling price for future reporting.
- Stock movement log entry for each sale.
- Database-side validation prevents negative stock. Sale, sale items, stock deduction and movement log are committed together or rolled back together.

**Important:** Payment methods are recorded as labels only. This version does not connect to mobile-money providers or banks, and selecting Credit does not create a full receivables/repayment system. The first sales screen records one product per sale; multi-product carts, receipts and customer accounts can be added in a later stage.

## Database migration — do this first
Stage 3 must already be installed successfully.

1. Open your Supabase project and go to **SQL Editor**.
2. Choose **New query**.
3. Open `supabase/stage4_sales.sql` from this package.
4. Copy the entire SQL file into the query editor and click **Run**.
5. Confirm Supabase reports success.

Do not rerun the original Foundation schema or the Stage 3 migration. This Stage 4 SQL is an additive migration and does not delete existing business, product or stock records.

## Upload to GitHub
Upload the contents of the `SmartBiz_Stage4` folder to the root of your existing `smartbiz` repository, replacing the previous Stage 3 files when GitHub asks. Keep the folder structure (`css`, `js`, `supabase`) intact.

## Test safely
Use a test product first. Add a product with a known stock quantity, record a small sale, and confirm:
- The sale appears in Recent sales.
- The product stock decreases by the sold quantity.
- A negative stock movement appears in Recent stock movements.
- Attempting to sell more than the available quantity is rejected.

## Configuration and security
`js/config.js` retains the Supabase Project URL and browser Publishable key from the uploaded Stage 3 package. A publishable key is intended for browser use. Never place a Supabase `service_role` or secret key in browser files.
