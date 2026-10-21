# PayApp payment integration

## Purpose
PayApp (Korean PG) is the active coin-charging method. Stripe, PayPal and Kakao Pay stay in the code but are disabled by default. Admin controls the switches and the PayApp keys; nothing secret lives in the Flutter app.

## Flow
1. App `POST /api/payapp/create` with `coins`, optional `coupon_banner_id`, `advertise_banner_id` (and `phone` only if the account has none).
2. Backend (`PayAppController`, `CoinPurchaseService`) recomputes the price (package + VAT - coupon), stores a `pending` payment, calls PayApp `payrequest` server-side and returns `payurl`.
3. App opens `payurl` in `PayAppCheckoutScreen` (WebView). Korean card/bank apps are opened via `url_launcher`.
4. PayApp POSTs to `POST /api/payapp/feedback`. Backend verifies `userid`, `linkkey`, `linkval`, `mul_no` and `price`, then credits coins once (`pay_state=4`) and answers `SUCCESS`.
5. App polls `GET /api/payapp/status/{id}` and shows the result. Coins are never credited from the client.

## Admin panel
Settings > "Payment Methods": enable switches for PayApp / Stripe / PayPal / Kakao Pay, and PayApp `userid`, `shopname`, `linkkey`, `linkval`. Secret fields are write-only; leave blank to keep the saved value. Public `/api/settings` never returns the PayApp keys; it returns `payment_methods` flags. Defaults: PayApp on, others off.

## Decisions
- `POST /api/coin-recharge` (client-confirmed) is now refused for disabled gateways and for `payapp`.
- Feedback is idempotent (payment must still be `pending`); cancellations (`pay_state` 8/16/31/32) mark `failed`, approval cancellations (9/64) mark `refunded` but coins are reversed manually by admin.
- Minimum payment is 1,000 KRW (PayApp rule).

## Deploy / test checklist
- Upload new/changed backend files, run `php artisan migrate`, enter the PayApp keys in the admin panel.
- The feedback URL must be publicly reachable: `https://<domain>/api/payapp/feedback`.
- Test: pay 1,000 KRW, coins credited once, repeated feedback does not double-credit, wrong `linkval` returns `FAIL`, disabling PayApp in admin hides it in the app.
