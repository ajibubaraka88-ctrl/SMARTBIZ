# SmartBiz — Stage 10: Payments & Delivery

This is the cumulative SmartBiz website package based on the working Stage 9 notification build. It preserves the existing marketplace, seller shops, customer cart/orders, messaging and notification badges, and adds manual payment recording and delivery tracking.

## What is new
- Checkout payment options: cash on delivery/collection, mobile money, and bank transfer.
- Customers can submit a mobile-money or bank-transfer provider, transaction/reference number, and optional payer phone against an order.
- Sellers and SmartBiz admins can manually confirm or reject submitted payment references. Cash-on-delivery orders can be marked paid after collection.
- Sellers/admins can set a delivery fee and update delivery status, tracking/rider/collection code, and a note for the customer.
- Customers can view payment, delivery, reference, fee and tracking updates in My Orders.
- All amounts are shown in TZS in the marketplace order screens, consistent with the existing Stage 8 order interface.

## Important payment limitation
This stage does **not** initiate, collect, transfer, or automatically verify money. A customer-submitted reference is only a claim awaiting manual checking against the seller's actual mobile-money/bank account. Do not mark a payment paid until the funds are confirmed. Real M-Pesa, Tigo Pesa, Airtel Money or bank gateway integration requires the relevant merchant accounts, provider approval and secure API credentials in a later stage. Never put secret credentials in browser JavaScript or GitHub.

## Installation
1. Open your SmartBiz Supabase project and go to **SQL Editor**.
2. Open `supabase/stage10_payments_delivery.sql` from this package, copy all its contents and run it. This migration adds columns and secure database functions; it does not replace your existing Stage 8/9 data.
3. Extract this ZIP on your computer.
4. Upload the contents of the `SmartBiz_Stage10_Payments_Delivery` folder to the root of your existing `smartbiz` GitHub repository, replacing files with the same paths. Keep the `css`, `js` and `supabase` folders.
5. Commit the changes and wait for Vercel to finish deploying.
6. Sign in with your customer account and test a small order using mobile money or cash on delivery. For a mobile-money test, enter a test reference only; do not send money unless you intend to complete a real transaction. Sign in separately as the seller to verify the reference and update delivery progress.

## Files
- `index.html` — SmartBiz interface and Stage 10 script inclusion
- `css/styles.css` — responsive payment/delivery styles
- `js/` — complete existing Stage 9 app plus Stage 10 functionality
- `supabase/stage10_payments_delivery.sql` — Stage 10 database migration
- `supabase/` — existing cumulative SQL migrations for reference; do not rerun older migrations unless needed

## Safety
Run the Stage 10 SQL migration before deploying the updated website. Keep the existing Supabase browser publishable key configuration in `js/config.js`; never add a Supabase service-role key to the website.


## Stage 11 — Product Ratings & Reviews
1. Run `supabase/stage11_product_ratings_reviews.sql` in Supabase SQL Editor after Stage 10.
2. Upload the extracted package contents to the existing GitHub repository, replacing matching files, then commit and wait for Vercel.
3. A customer can review a product only after its order is marked Delivered or Completed. Reviews are submitted as Pending and become public after SmartBiz admin approval.
4. Sellers can read approved reviews and reply. Admins can approve or reject pending reviews.

Ratings are tied to a real order item, preventing unverified purchases from submitting product reviews. The migration does not modify existing order, payment, delivery, messaging, or notification records.


## Stage 12 — SmartBiz Intelligence & Business Analytics
This cumulative package includes the confirmed Stage 11 review visibility/approval fix and adds read-only analytics dashboards.

### Seller business intelligence
- Revenue combines in-store sales and non-cancelled marketplace orders.
- Estimated gross profit uses recorded POS item costs and the current product cost for marketplace items. It is explicitly an estimate, not net profit.
- Daily revenue trend, best-selling products, marketplace order statuses, low-stock/out-of-stock counts, unique and repeat marketplace buyers.
- Reporting periods: 7, 30, 90 or 365 days.

### SmartBiz admin marketplace intelligence
- Marketplace revenue and order counts, paid/pending payment counts, customer and seller counts, active published products, pending reviews, order statuses and top shops.

### Installation
1. In Supabase SQL Editor, run `supabase/stage12_business_intelligence.sql` after the previous migrations.
2. Extract this ZIP and upload the contents of `SmartBiz_Stage12_Business_Intelligence` to the root of the existing GitHub repository, replacing matching files. Keep the existing `js/config.js` Supabase URL and browser publishable key unchanged.
3. Commit and wait for Vercel deployment.
4. Sign in as a seller, open a business workspace and choose **BUSINESS INTELLIGENCE**. Sign in as admin to see **Marketplace intelligence**.

The analytics RPCs are read-only and enforce seller business membership or SmartBiz admin access in the database. No data is fabricated: empty periods show zero/no activity. Gross profit is not net profit; operating expenses, taxes, refunds, delivery costs and settlement fees are not included. Marketplace profit uses current product cost, not a historical cost snapshot. Admin marketplace revenue is order volume, not SmartBiz commission or platform income.
