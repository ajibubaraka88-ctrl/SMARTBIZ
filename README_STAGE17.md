# SmartBiz Stage 17 — Seller Operations Upgrade

## Included
- Seller Operations Centre on the selected business workspace.
- Live active-product, low-stock, out-of-stock and actionable-order overview.
- Inventory attention table and advisory restocking suggestions.
- Inventory CSV export.
- Daily operations checklist saved per shop in the seller's browser.

## Install
1. In Supabase SQL Editor, run `supabase/stage17_seller_operations_upgrade.sql`. This migration intentionally makes no schema changes; it confirms the stage is compatible with the existing RLS-protected Stage 3 and Stage 8 tables.
2. Extract this ZIP and upload the contents of `SmartBiz_Stage12_Business_Intelligence` into the root of your existing GitHub `smartbiz` repository, replacing matching files.
3. Commit and wait for Vercel deployment.

## Test
1. Sign in as an approved seller and open a business workspace.
2. Scroll below the selected business details to Seller Operations Centre.
3. Confirm active products and stock alerts load.
4. Confirm outstanding orders appear when present.
5. Export inventory CSV and open it in a spreadsheet.
6. Tick checklist items, refresh the page, and confirm they remain checked in the same browser.
7. Confirm existing orders, messages, promotions, loyalty, search and recommendations still work.

## Notes
- Restock suggestions are guidance only and never change stock automatically.
- Checklist state is browser-local, not synchronised between devices.
- The dashboard respects existing Supabase Row Level Security.
