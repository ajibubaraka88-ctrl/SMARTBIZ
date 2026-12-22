# SmartBiz Stage 12 — Seller Intelligence Entry Fix

This is a small front-end correction for the Stage 12 Business Intelligence package. It adds a clearly visible BUSINESS INTELLIGENCE entry button to the seller workspace toolbar, alongside Orders, Messages and Product Reviews.

## Install
1. Extract this ZIP.
2. Upload `SmartBiz_Stage12_Seller_Intelligence_Entry_Fix/index.html` to the root of your GitHub repository, replacing `index.html`.
3. Upload `SmartBiz_Stage12_Seller_Intelligence_Entry_Fix/js/stage12.js` to `js/stage12.js`, replacing the existing file.
4. Commit and wait for Vercel deployment.

No SQL migration is required. Keep your existing `js/config.js` unchanged.

## How sellers use it
A seller opens their business workspace first, then selects BUSINESS INTELLIGENCE. If no business is selected yet, the button explains that a workspace must be opened. Reports remain scoped to the selected business.
