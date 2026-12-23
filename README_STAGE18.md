# SmartBiz Stage 18 — Admin & Marketplace Control

This upgrade adds an administrator control centre for account oversight, product moderation, order monitoring, customer/seller reports and an audit log. It preserves Stages 1–17.

## Installation
1. In Supabase Dashboard, open **SQL Editor**.
2. Open `supabase/stage18_admin_marketplace_control.sql`, copy the complete SQL, and run it. Expect the final status row confirming completion.
3. Extract this ZIP. Open the `SmartBiz_Stage12_Business_Intelligence` folder.
4. Upload the **contents** of that folder into the root of your existing GitHub `smartbiz` repository, replacing matching files. Keep the existing folder structure.
5. Commit the changes and wait for Vercel to finish deploying.
6. Sign in using the existing SmartBiz administrator account and open the Admin dashboard. Scroll to **Admin & Marketplace Control Centre**.

## Test checklist
- Overview shows customer/seller/product/order counts and recent order information.
- Accounts & sellers: search accounts; suspend a non-admin test account; verify it is marked suspended; reactivate it. Do not suspend the only admin account.
- Products: hide a test product and confirm it no longer appears publicly; restore it and confirm its normal publication setting is respected.
- Orders: verify existing marketplace orders and statuses appear. This is monitoring only; sellers continue managing fulfilment in their existing order workflow.
- Reports: the page is ready to review reports submitted through the `marketplace_reports` table.
- Activity log: verify account/product/report actions are recorded.

## Important notes
- The migration adds moderation and reporting fields/tables and secure admin-only database functions. It does not delete existing products, customers, orders or seller records.
- Suspending an account does not delete it. Seller approval status is preserved, so reactivation restores the previous seller approval state. Suspended accounts are signed out when they next load the app, and a suspended customer cannot place new marketplace orders.
- Product hiding is separate from seller publication status. Restoring a product returns it to its previous active/published state.
- The reports screen displays reports submitted to `marketplace_reports`; this stage provides the secure reporting storage and admin review workflow. A customer-facing report submission form can be added in a later enhancement.
- The package was syntax-checked and archive-checked. Live Supabase/Vercel behaviour must be confirmed in your deployment.
