# SmartBiz Stage 16 — Advanced Search & Recommendations

## What's new
- Live product/shop/category/location search suggestions while customers type.
- Keyboard navigation for search suggestions (arrow keys, Enter, Escape).
- Personalised product suggestions based on categories of products the customer has viewed.
- Trending products based on recorded product views in the last 30 days, with stock as a fallback ranking signal.
- Recently viewed products saved in the customer's browser, including for guests.
- Signed-in discovery events stored securely in Supabase under the customer's own account.
- Keeps the existing marketplace filters, sorting, wishlist, promotions, cart and Stage 15 loyalty features.

## Installation
1. In Supabase, open SQL Editor and run `supabase/stage16_advanced_search_recommendations.sql` once.
2. Extract this ZIP.
3. Open the `SmartBiz_Stage12_Business_Intelligence` folder and upload its contents to the root of your existing `smartbiz` GitHub repository. Replace matching files when prompted.
4. Commit the changes and wait for Vercel to finish deploying.
5. Open the marketplace and test search, suggestions, recently viewed and recommendations.

## How recommendations work
This release uses transparent, lightweight discovery signals: category similarity from products viewed by the customer, plus aggregate product views from the last 30 days for the trending list. It is a practical recommendation baseline, not a trained machine-learning model. Recommendations improve as more customers browse SmartBiz.

## Privacy and controls
- Signed-in search and product-view events are visible only to the user who created them and SmartBiz admins.
- Anonymous browsing history stays in that browser's local storage and can be cleared with the Clear history control.
- Admins can manually prune events older than 180 days using `select public.smartbiz_prune_discovery_events();` while signed in as an admin.
- No customer contact information or payment details are stored in discovery events.

## Test checklist
- Search for part of a product name and choose a suggestion.
- Search for a shop name or location.
- Open product details; it should be added to Recently viewed.
- Visit a few products from the same category; recommendations should begin reflecting that category.
- Open a second browser/device or use another account to generate view activity; Trending should update after marketplace refresh.
- Add a product to cart and verify checkout still works.
- Verify wishlist, promotion pricing and Stage 15 loyalty remain available.
