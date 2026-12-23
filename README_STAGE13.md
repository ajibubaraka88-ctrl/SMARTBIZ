# SmartBiz Stage 13 – Marketplace Growth & Customer Experience

This additive upgrade is built on the Stage 12 SmartBiz package.

## Included in this first Stage 13 release
- Customer wishlist: signed-in customers can save and remove published products.
- Wishlist count and saved-product panel.
- Marketplace price range filters.
- Product sorting by newest, price (ascending/descending), and name.
- Existing keyword and category search remains available.
- Existing cart, messaging, review, payment, delivery, notifications and intelligence files are preserved.

## Install
1. Run `supabase/stage13_marketplace_growth.sql` in Supabase SQL Editor.
2. Upload the extracted package contents to the existing GitHub repository, replacing matching files.
3. Commit and wait for Vercel deployment.
4. Open the marketplace as a customer, sign in, save a product and test the wishlist, filters and sorting.

## Security
Wishlist rows are protected by Row Level Security; users can only read, add or remove their own saved products. Public product visibility continues to be governed by existing Stage 7 policies.

## Notes
This release does not yet include seller discount/coupon campaigns or admin-curated featured placements. Those require their own pricing and approval rules and will be delivered as the next Stage 13 expansion after this foundation is verified.
