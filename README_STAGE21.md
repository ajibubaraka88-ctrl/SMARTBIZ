# Blessyl Smart Market – Phase 2, Stage 21
## Multi-Branch Business Management

### What this stage adds
- Create and maintain multiple physical branches for a business.
- Activate/deactivate branches without deleting their history.
- Allocate product quantities separately to each branch.
- Create auditable stock-transfer requests between branches.
- Branch-level records are protected by Supabase RLS using business membership.

### Important stock behaviour
Existing Stage 3 inventory remains the business-wide/central stock and is not altered by this stage. Branch inventory is a separate allocation ledger. Creating a transfer request does not move stock automatically. Dispatch/receipt workflow and automatic stock reconciliation are deliberately reserved for a later hardened transfer stage; do not treat a request as a completed transfer.

### Installation
1. In Supabase SQL Editor, run `supabase/stage21_multi_branch_management.sql`.
2. Extract this ZIP.
3. Upload the contents of `Blessyl_Smart_Market_Stage20_Dashboard_Redesign` to the root of the existing GitHub repository, replacing matching files.
4. Commit and wait for Vercel deployment.
5. Sign in as an existing approved seller, open a business workspace and scroll to **Multi-Branch Management**.

### Test
- Create two branches with distinct names and addresses.
- Confirm both appear under Your branches.
- Allocate a product and quantity to each branch; confirm they save.
- Create a transfer request from one branch to the other; confirm it appears as `requested`.
- Confirm existing central inventory, sales, orders, marketplace and dashboards still work.

### Security / limitations
The migration enables RLS and limits access to users who are members of the related business. It does not automatically promote or assign new staff roles. Branch inventory is not yet wired into marketplace checkout or the existing sales deduction logic. Do not promise branch-specific fulfilment until a later stage integrates order routing and atomic stock movement. The UI and migration have been syntax/structure checked but require live Supabase/Vercel testing.
