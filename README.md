# SmartBiz Stage 7 — Public Marketplace & Product Discovery

## What is included
- Public marketplace page accessible from the header and customer dashboard.
- Search and category filters for published products.
- Product cards with optional image, price, stock availability, approved shop name, location and contact details.
- Seller product form now supports an image URL and an explicit publish checkbox. Existing products stay private until a seller publishes them.
- Public database policies expose only active, published products belonging to approved sellers with a saved shop profile.
- Existing seller inventory, sales, admin and shop management features are retained.

## Installation
1. In Supabase SQL Editor, run `supabase/stage7_public_marketplace.sql` once.
2. Extract this ZIP. Upload the CONTENTS of `SmartBiz_Stage7` into the root of the existing `smartbiz` GitHub repository, replacing files when asked.
3. Commit the changes and wait for Vercel deployment. No local code editor is required.

## Publishing products
Open Seller dashboard → business workspace → Products & inventory. Add or edit a product, provide an optional public image URL, tick **Publish this product in the public marketplace**, and save. Only approved sellers with a saved shop profile can appear publicly. Unchecked products remain private.

## Important
- Product image URL must be a publicly accessible HTTPS image URL.
- This stage is product discovery only. Cart, checkout, payment gateway and order processing are later stages.
- Do not put a Supabase service-role key in browser files.
