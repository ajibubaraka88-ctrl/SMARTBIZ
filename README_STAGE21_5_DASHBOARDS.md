# Blessyl Smart Market – Stage 21.5 Professional Dashboards

Adds a reference-inspired analytics dashboard to the seller business workspace and administrator panel.

## Dashboard features
- Purple-accented, clean admin analytics visual language inspired by the user-provided reference.
- Seller dashboard scoped to the currently selected business: recent sales, branch count/list, active products, low-stock indicator, recent marketplace orders and branch-allocated stock.
- Admin dashboard: accessible account/product/order/branch counts, seller shop overview, recent orders and system indicators.
- Refresh controls and responsive layout.
- Uses existing Supabase tables; no SQL migration is required.

## Install
1. Extract the ZIP.
2. Upload the contents of `SMARTBIZ-main` to the existing GitHub repository root, replacing matching files.
3. Commit and wait for Vercel deployment.
4. Test with an approved seller (open a business workspace) and an administrator.

## Notes
- Dashboard metrics are read from existing tables and respect current Supabase RLS. If a query is denied or unavailable, the relevant panel reports that rather than inventing a value.
- Seller sales card sums the latest seven accessible sales records, not lifetime revenue.
- Branch inventory is still a separate allocation ledger and is not automatically integrated with central stock, sales deduction or marketplace fulfilment.
- The chart visualises the recent records returned; it is not a daily time-series aggregation.
- No schema changes or SQL are needed. This package must be tested against the live project.
