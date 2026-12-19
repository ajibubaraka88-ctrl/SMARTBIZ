# SmartBiz Stage 8 — Seller Product Photo Upload

This add-on keeps the existing Stage 8 cart, orders, product filter fix and marketplace features. It adds direct image uploads from a seller's phone or computer while retaining the optional image URL field.

## Features
- Seller can select a JPG, PNG, WEBP or GIF image (maximum 5 MB).
- Shows a local preview before saving.
- Uploads the image to the Supabase Storage `product-images` bucket.
- Saves the public image URL into the existing `products.image_url` field, so marketplace cards and cart/order images can use it.
- Existing image URLs remain supported.
- Storage policies allow public viewing, but only an authenticated, approved seller can upload/manage files inside their own user-ID folder.

## Install
1. In Supabase SQL Editor, run `supabase/stage8_product_photo_uploads.sql` once. This creates/configures the Storage bucket and its access policies.
2. Extract this ZIP. Upload everything inside `SmartBiz_Stage8_Product_Photo_Upload` to the root of the existing GitHub `smartbiz` repository, replacing matching files.
3. Commit and wait for Vercel deployment.
4. Log in as the approved Seller, open Products & Inventory, edit or add a product, choose a photo, and save.
5. To show it publicly, tick the existing publish checkbox.

Do not rerun the earlier Stage 3–8 migrations. Only run the new `stage8_product_photo_uploads.sql` file for this add-on. Never put a Supabase service-role key in browser code.
