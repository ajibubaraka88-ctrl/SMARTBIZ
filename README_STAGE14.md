# SmartBiz Stage 14 – Seller Growth & Promotions

## What is included
- Seller creates time-limited product discount campaigns (percentage or fixed TZS amount).
- Seller can pause, resume or end a campaign.
- Active scheduled campaigns show sale badges and old/new prices in the marketplace.
- Checkout recalculates valid discounts securely in Supabase; browser/cart prices are never trusted.
- Admin can view marketplace promotions.
- Existing Stage 1–13 files and SQL migrations are included.

## Installation
1. Extract this ZIP.
2. In Supabase SQL Editor, run `supabase/stage14_seller_growth_promotions.sql` once.
3. Upload the contents of the `SmartBiz_Stage12_Business_Intelligence` folder to the root of your existing `smartbiz` GitHub repository, replacing matching files.
4. Commit changes and wait for Vercel deployment.
5. Sign in as an approved seller, open a business workspace, and create a promotion for a published product.
6. Open Marketplace in a customer session and confirm the sale badge and discounted price. Add the item to cart and complete a test checkout to verify the discounted total.
7. Sign in as admin to review all campaigns.

## Important
- The checkout applies a promotion only while its status is `active` and the current time is within its start/end period.
- Percentage discounts are limited to 90%. Fixed discounts cannot reduce the final price below zero.
- A campaign does not automatically change the product's base selling price.
- No payment gateway is added; existing SmartBiz payment arrangements remain unchanged.
