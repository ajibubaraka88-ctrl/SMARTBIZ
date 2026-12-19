# SmartBiz Stage 8 — Shopping Cart & Orders

## What this upgrade adds
- Public visitors can add published products from approved shops to a browser cart.
- Cart persists in the same browser while the customer signs in/registers.
- Customer checkout requires a customer account and delivery/contact details.
- Checkout creates one seller-specific order per shop in a multi-shop cart.
- Stock is validated and deducted atomically during successful checkout; stock movements are recorded.
- Customers can see their order history. Sellers can view their own orders and update fulfilment status. Admins can view marketplace orders.
- Payment is recorded as pending; no gateway or money collection is implemented.

## Installation
1. In Supabase SQL Editor, run `supabase/stage8_shopping_cart_orders.sql` once.
2. Extract this ZIP and upload everything inside the `SmartBiz_Stage8_Shopping_Cart_Orders` folder to the existing GitHub repository root, replacing matching files.
3. Commit and wait for Vercel deployment.
4. Test with a customer account and a published product with stock available.

## Notes
- Existing Stage 3–7 SQL migrations are included for reference only. Do not rerun them.
- Customers must use a Customer account. Seller/admin accounts cannot place customer orders.
- Sellers can only view/manage orders for their own business.
- Orders are split by shop so each seller has an independent order to fulfil.
- Cash on delivery/collection, mobile money and bank transfer are recorded as preferences only. All orders start with payment status `pending`.


## Stage 8 product category filter fix
This update fixes category tiles such as “Food & Groceries” so they map to seller product category values such as FOOD and clear conflicting search text. No database migration or SQL rerun is required. Upload all files in this package to the GitHub repository root, replacing existing files.
