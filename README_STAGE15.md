# SmartBiz Stage 15 — Customer Loyalty & Rewards

This package builds on the working Stage 13 marketplace baseline and preserves the existing Stage 12 predictive intelligence and Stage 13 marketplace improvements.

## Features

- Customers earn loyalty points when a marketplace order is marked **Completed**.
- Default earning rate: **1 point for every TZS 1,000** of completed order value. SmartBiz admins can change the rate.
- Customer membership levels are based on lifetime points earned: Bronze (0–499), Silver (500–1,999), Gold (2,000+).
- Customers can view their current points balance, lifetime earned points, points history and available rewards.
- Customers can redeem points for reward vouchers. Each redemption creates a unique reward code and deducts points transactionally.
- Sellers can publish, pause and resume special loyalty offers for Bronze, Silver or Gold customers.
- Admins can view platform-wide loyalty totals and change the earning rate.
- RLS policies protect customer records and restrict seller offer management to the seller's own business.

## Installation

1. Open your Supabase project and go to **SQL Editor**.
2. Open `supabase/stage15_customer_loyalty_rewards.sql`, copy all its contents and run it once.
3. Confirm Supabase reports success.
4. Extract this ZIP file.
5. Upload the contents of the `SmartBiz_Stage12_Business_Intelligence` folder into the root of your existing `smartbiz` GitHub repository. Replace matching files when GitHub asks. Do not create an extra nested project folder.
6. Commit the changes and wait for the Vercel deployment to finish.
7. Open SmartBiz and sign in again if needed.

## Test checklist

1. As a customer, open **My rewards & loyalty points**. The reward catalogue and current points should load.
2. Complete a real marketplace order by having the seller update its status to **Completed**. The customer should receive points based on the order subtotal.
3. Check the points history and membership level.
4. When enough points are available, redeem a reward and confirm a unique voucher code appears and the points balance decreases.
5. As a seller, open a business workspace and publish a loyalty offer. Pause and resume it.
6. As a customer, check **Special offers from shops** for currently active offers.
7. As an admin, check the loyalty totals and change the earning rate if desired.

## Important operating notes

- Points are awarded only for orders that transition to **Completed** after this migration is installed. Earlier completed orders are not credited automatically.
- Reward voucher codes are issued and recorded by SmartBiz. In this stage, customers present the code to a participating seller for manual validation/fulfilment; voucher value is not automatically deducted from checkout totals and is not a payment transaction.
- Seller loyalty offers are promotional notices. The seller is responsible for honouring the offer terms shown to customers.
- Membership levels use lifetime points earned; redeemed points do not lower a customer's tier.
- No existing orders, products, sales, messages, reviews, inventory, marketplace features or Stage 12 intelligence data are deleted by this migration.
