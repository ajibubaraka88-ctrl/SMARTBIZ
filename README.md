# SmartBiz — Stage 5: User Accounts and Roles

This package extends SmartBiz Stage 4. It preserves the existing seller workspace, products, inventory, stock movement history and sales features.

## What Stage 5 adds
- Public registration choice: Customer or Seller.
- Customer accounts can register freely.
- Seller accounts submit a business application for SmartBiz review.
- Pending or rejected sellers cannot open the seller workspace or publish a shop.
- Approved sellers can access their existing seller workspace (existing Stage 3/4 businesses are preserved and treated as approved sellers).
- Administrator dashboard to review seller applications and approve or reject them.
- Account profiles and seller-approval status stored in Supabase.

The public product marketplace, customer shopping/cart, online orders, messaging and payment processing are later stages. Approval in Stage 5 establishes seller eligibility; public shop listings will be built in a later stage.

## Step 1 — Apply the database migration
Prerequisite: Foundation, Stage 3 and Stage 4 SQL migrations must already have completed.

1. Open Supabase → SQL Editor → New query.
2. Open `supabase/stage5_user_accounts_roles.sql`.
3. Copy the full file into SQL Editor and click Run.
4. Confirm the migration succeeds.

This migration adds `profiles` and `seller_applications`, role/security functions and a seller-review function. It does not delete existing businesses, products, stock or sales.

## Step 2 — Make your own account the first SmartBiz administrator
Admin accounts must be granted manually by the project owner; nobody can choose Admin on the public sign-up form.

1. Create a separate SmartBiz account using an email address you control. Register it as a Customer and confirm the email if Supabase requests it. Use this account only for platform administration so your existing seller account and seller workspace remain separate.
2. In SQL Editor, create a separate new query and run this statement after replacing the example email with the dedicated administrator account's login email:

```sql
update public.profiles
set account_type = 'admin', updated_at = now()
where email = lower('REPLACE_WITH_YOUR_SMARTBIZ_ADMIN_EMAIL');
```

3. Check the result. It should update exactly one profile row. If it updates zero rows, log in to SmartBiz once with the new administrator account so the profile is created, then retry with the exact email used for that account.

Do not share your password or secret/service_role keys. Never grant admin to an account you do not control.

## Step 3 — Upload to GitHub
Upload the contents of the `SmartBiz_Stage5` folder to the root of your existing `smartbiz` repository, replacing the previous Stage 4 files. Keep `css`, `js` and `supabase` folders at the repository root. Commit the changes. Vercel should deploy from the connected GitHub repository.

## Step 4 — Test roles
- Create a new Customer account. It should see the customer welcome screen, not the seller workspace.
- Create a new Seller account. Submit a seller application; it should show Pending review.
- Log in with the administrator account. Review the seller application and approve or reject it.
- Log back in as the seller. Approval should make the seller workspace available.
- Log in with your existing seller account. Its existing businesses, products and sales should still be available.

## Important
- Supabase email confirmation settings still apply to new registrations.
- Seller approval does not yet publish a public shop; public marketplace listings are a later stage.
- Payment gateway integration, customer shopping cart, orders, delivery and buyer-seller messaging are not part of Stage 5.
- Browser configuration continues to use the existing Supabase URL and publishable key in `js/config.js`. Never put a service_role key in browser code.
