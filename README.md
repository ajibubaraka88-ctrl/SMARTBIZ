# SmartBiz Stage 12 – Predictive Intelligence Upgrade

This is an additive upgrade to the existing Stage 12 seller Business Intelligence dashboard.

## New capabilities
- Short-term 7-day sales outlook based on a transparent weighted average of recent daily revenue and a capped recent-week trend.
- Stock-cover estimates and reorder suggestions using the last 30 days of POS and non-cancelled marketplace item quantities, targeting approximately 14 days of stock.
- 90-day repeat-buyer and one-time-buyer summary for the selected seller business.

These are statistical heuristics, not a trained machine-learning model. Forecasts can be limited or unavailable when there is insufficient sales history. Restock quantities are suggestions only; sellers should consider supplier lead times, seasonality, cash flow and upcoming promotions.

## Install
1. In Supabase SQL Editor, run `supabase/stage12_predictive_intelligence.sql`.
2. Upload `js/stage12.js` to the matching `js` folder in the existing SmartBiz GitHub repository, replacing the current file.
3. Commit and wait for Vercel deployment.
4. Sign in as an approved seller, open a business workspace, open Business Intelligence, then press Refresh.

No existing sales, orders, stock, product, payment, review or messaging records are changed. No new secrets or configuration keys are required. The existing Stage 12 `index.html`, `app.js`, `config.js`, and seller workspace loop fix should remain in place.

## Notes
- SQL function is read-only and checks `public.is_business_member(business_id_input)`.
- POS sales use `sales` and `sale_items`.
- Marketplace sales use non-cancelled `marketplace_orders` and `marketplace_order_items`.
- Profit is not forecast here. Existing gross-profit estimate is not net profit.
