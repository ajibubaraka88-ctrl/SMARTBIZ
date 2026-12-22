# SmartBiz Stage 9 Upgrade — Notification Badges

Adds red unread-count badges for messages, new seller orders, and customer order-status responses. Counts refresh automatically about every 8 seconds. Opening a conversation marks incoming messages as read; opening the seller Orders section marks order notifications as read.

## Supabase
1. Run `supabase/stage9_notification_badges.sql` once in Supabase SQL Editor, after the original Stage 9 messaging SQL.
2. Do not rerun Stages 3–9.

## GitHub and Vercel
Upload the contents of this folder to the existing SmartBiz repository root, replacing matching files, then commit. Vercel should deploy automatically.

## Notes
- Message badges count unread incoming messages for the signed-in user.
- Seller order badges count new order notifications. Customer order badges count seller order-status updates.
- Notifications are private to their recipient through Row Level Security.
- Polling refreshes counts every 8 seconds; no external notification service is required.
