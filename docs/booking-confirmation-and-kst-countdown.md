# Booking confirmation, KST countdown, and counselor waiting alert

## Auto Accept vs Manual Review

When a user books a scheduled appointment (`POST appointment-store`), the Flutter app does **not** send `counselor_status`. The backend sets it from the counselor **service** field `booking_confirmation`:

| Service setting | New booking `counselor_status` | Counselor UI |
|---|---|---|
| `auto` (Auto Accept) | `accept` | Reschedule (no Accept/Decline) |
| `manual` (Manual Review) | `pending` | Accept / Decline |

**Existing services** keep whatever is stored in the DB. If bookings still auto-confirm, edit that service and set **Manual Review**.

**New services** default to `manual` in the Flutter create-service form.

## Countdown timezone (KST)

Appointment slot times are **KST wall-clock**. User and counselor countdowns both use `KstDateTimeService.remainingUntilKst`.

## Counselor waiting alert (scheduled Join)

When a counselor joins a **scheduled** reservation (video / voice / chat):

1. **Primary:** Firestore `join_alerts/{appointmentId}` on database id `deepinheart`
2. **Secondary:** FCM push with `type=counselor_waiting`

The user app listens after login / on Home and shows a forced dialog:

- EN: `Counselor {name} is currently waiting for you to join the consultation.`
- KO: `{name} 상담사가 당신의 상담 참여를 현재 기다리고 있습니다.`

If no dialog appears: check counselor logs for `join_alerts published` or `No user_id`, and Firestore rules allowing `join_alerts` read/write on the `deepinheart` database.
