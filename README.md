# SmartBiz Stage 9 – Buyer–Seller Messaging

This package builds on the tested Stage 8 Seller Orders Fix package. It preserves existing marketplace, cart, checkout, seller product photo upload, customer order history and seller order management features.

## Features
- Customers can start a private conversation from a published marketplace product using **Message seller**.
- Customers and sellers can open the Messages area from the header or their account/workspace.
- Conversation history is stored in Supabase.
- Both participants can send replies; the conversation list and open thread refresh automatically every 9 seconds.
- Row Level Security limits conversation and message reads to the customer and members of the relevant seller business.
- Message bodies are limited to 3,000 characters.

## Installation
1. Extract this ZIP.
2. In Supabase → SQL Editor, run only `supabase/stage9_buyer_seller_messaging.sql`. Do not rerun Stages 3–8.
3. Upload everything inside this folder to the root of the existing GitHub `smartbiz` repository, replacing matching files.
4. Commit the changes and wait for Vercel to deploy.
5. Sign in as a customer, open a published product, and choose **Message seller**. Then sign in as the seller and open **Messages** to reply.

## Notes
- A customer must be signed in to start a conversation.
- Only approved sellers with a ready shop and published products can be contacted from product cards.
- No external chat service or paid messaging provider is required. Supabase stores the messages.
- Supabase Realtime publication is enabled when available; the interface also polls for updates every 9 seconds.
- No payment, delivery or unrelated Stage 8 behaviour is changed.
