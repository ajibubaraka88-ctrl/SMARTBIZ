# SmartBiz Stage 6 — Seller Shop Management

This package continues from the working Stage 5 deployment. It preserves the existing Customer, Seller and Admin accounts, business workspaces, products, stock movements and sales.

## What Stage 6 adds
- Approved sellers can create and edit a shop profile for an existing business workspace.
- Shop profile fields: shop name, category, contact phone, location, optional email, logo image URL and description.
- Each shop receives a unique internal URL slug.
- Admins can view saved seller shop profiles from the Admin dashboard.
- Shop profiles remain private in this stage. They are NOT published to the public marketplace yet; that is Stage 7.
- Unapproved sellers cannot create or edit shop profiles. Seller approval remains controlled by SmartBiz Admin.

## Step 1 — Run the Stage 6 database SQL
1. Open Supabase Dashboard → your SmartBiz project → SQL Editor.
2. Click New query.
3. Open `supabase/stage6_seller_shop_management.sql` from this package and copy all its contents.
4. Paste into SQL Editor and click Run.
5. Confirm Supabase reports Success. Do not rerun Stage 3, 4 or 5 SQL.

## Step 2 — Deploy the website
1. Extract this ZIP.
2. Open the `SmartBiz_Stage6` folder.
3. Upload the contents of that folder (index.html, css, js, supabase and README) to the root of your existing GitHub `smartbiz` repository, replacing the old files.
4. Commit the changes. Vercel should deploy automatically.

## Step 3 — Test using your existing approved Seller account
1. Log out of SmartBiz Admin.
2. Log in using your original Stage 4 Seller account.
3. Open the existing business workspace.
4. Find **My shop profile** above Products & Inventory.
5. Complete the shop name, category, phone and location. Optional fields can be left blank.
6. Click **Save shop profile**. You should see “Shop profile saved successfully”.
7. Log out and sign in as Admin. The new shop should appear under **Seller shops**.

## Important notes
- Do not create another account. Use the original approved Seller account for this test.
- Do not change your Admin account or existing business data.
- The logo field accepts an image URL; it does not upload a file.
- Saving a shop profile does not publish it publicly. Public marketplace listing and product discovery are Stage 7.
- Existing seller products, stock and sales are not modified by this migration.

## Troubleshooting
If SQL reports an error, stop and send a screenshot before deploying. If the shop profile form reports a permission error, confirm that the account is approved and that it is a member of the selected business workspace. If GitHub/Vercel deployment fails, send the deployment error screenshot.
