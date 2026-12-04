# PayPal coin recharge flow

## Purpose
Credit coins after a PayPal (USD) payment without ever losing a paid order.

## Flow
1. `PaymentProvider.initiatePayPalPayment` opens `PaypalCheckoutView` (v1 Payments API).
2. On success the package returns `{error, message, data: <PayPal execute response>}`.
   The real payment id is `data.id` (`PAYID-...`); it is used as `transaction_id`.
   Only a small meta (payment id, payer id, state, amount, currency) is sent, not the full PayPal response.
3. `_rechargeCoins` stores the request in SharedPreferences (`pending_paypal_recharges`),
   then calls `POST /coin-recharge` up to 3 times.
4. The server (`PaymentController::recharge`) verifies the payment with PayPal
   (`PayPalService::verifyPayment`: state `approved`, currency USD, total >= quote) before crediting.
5. The pending record is removed on a definite answer. If the answer is non-JSON, a 5xx, or a network error,
   it stays stored and is retried when the Coin Charging screen opens (`retryPendingRecharges`).
   A 422 "already been taken" is treated as already credited (idempotent).

## Decisions
- `api/*` errors are always rendered as JSON (`bootstrap/app.php`).
- Other payment methods keep the single-attempt behaviour.

## Recovery of an old paid-but-uncredited order
Use the key-gated one-shot script `public/paypal_credit_once.php` (dry run first, then `&confirm=1`), then delete it.
