-- SmartBiz Stage 17 — Seller Operations Upgrade
-- This stage uses existing products, seller_shops and marketplace_orders tables.
-- No new database objects are required: the operations centre reads data through
-- existing RLS-protected tables and exports inventory locally as CSV.
-- Restocking quantities are advisory estimates based on current stock and the
-- seller-defined low_stock_threshold; they do not modify inventory automatically.
select 'SmartBiz Stage 17 operations upgrade: no schema changes required.' as status;
