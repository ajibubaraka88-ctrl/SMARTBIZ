# SmartBiz Stage 7 — Visual Marketplace Homepage Upgrade

This is a front-end upgrade of the existing Stage 7 marketplace. It retains the existing Supabase configuration, authentication, customer/seller/admin experiences, seller shop management, inventory and sales features, and Stage 7 public product visibility rules.

## What changed
- Shopping-style public homepage with a prominent search area and photographic category tiles.
- Featured products populated from active, published products belonging to approved sellers with public shop profiles.
- Search, category filtering and refresh.
- Seller call-to-action and sign-in/join links.
- Customers can browse without signing in. A customer account is required to proceed from a product's Buy / enquire action.
- Responsive desktop and mobile layouts.
- Category photos are illustrative; product photos and product information come from seller listings.

## Install
1. Do not rerun the Stage 7 SQL; it has already been run successfully.
2. Extract this ZIP. Upload the CONTENTS of `SmartBiz_Stage7_Visual_Homepage` into the root of your existing `smartbiz` GitHub repository, replacing the matching files.
3. Commit the changes and wait for Vercel to deploy.
4. Open the site and click Marketplace.

## Notes
- No new database migration is required.
- Existing products remain private unless an approved seller publishes them.
- Category photos are sample imagery to make the homepage useful before sellers add listings. Replace them later if desired.
- Buy / enquire currently enforces customer sign-in. Cart, checkout and order processing are planned for the next stage.
- Never put a Supabase service-role key in browser files.
