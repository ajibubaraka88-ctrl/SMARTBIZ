# SmartBiz Stage 19 — Security, Performance & Quality Assurance

This upgrade builds on the working Stage 18 Admin & Marketplace Control Centre.

## Included
- Admin-only Platform Health & Security Centre.
- Auth session and database connectivity checks.
- Read-only Row Level Security (RLS) status audit for core marketplace tables.
- Targeted indexes for frequent product, order, profile, report and activity-log lookups.
- Clear warnings when an audited table is missing or RLS is disabled.

## Installation
1. In Supabase, open SQL Editor.
2. Copy and run `supabase/stage19_security_performance_qa.sql`.
3. Extract this ZIP.
4. Upload the contents of `SmartBiz_Stage12_Business_Intelligence` to the root of the existing `smartbiz` GitHub repository, replacing matching files.
5. Commit and wait for Vercel deployment.
6. Sign in with the existing administrator account. Open the Admin dashboard and find **Platform Health & Security Centre** below the Stage 18 control centre. Select **Run checks**.

## Notes
- The SQL migration is safe to re-run and does not drop or weaken existing policies.
- The audit reports whether RLS is enabled and how many policies exist; it does not certify that every policy is logically correct or replace a professional penetration test.
- Index creation may take a short time depending on table size.
- No service-role key or secret is added to browser code.
- Existing SmartBiz features from Stages 1–18 are retained.
