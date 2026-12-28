# LabLink • CSCI410 Project 2, version 2

LabLink is an Android app for borrowing campus lab equipment. Students check availability and reserve items, attendants manage inventory and handovers, and admins review the loan ledger and usage charts.

| Component | Implementation |
| --- | --- |
| Mobile app | Flutter and Dart with Android Keystore session storage |
| API | Hosted PHP with PDO |
| Database | MySQL schema deployed on MariaDB 10.11 for the class demo |
| Reminders | Scheduled PHP requests, email and an in-app reminder list |

## 1. Set up hosting

Use a hosting account with HTTPS, PHP 8.2+, PDO MySQL, GD, a working mail sender and an online MySQL 8.0.16+ or compatible database.

1. Create an empty **online** database. Grant a dedicated database user access to this database. Import lablink.sql once in the hosting dashboard or phpMyAdmin. Use a separate import account for table creation if available.
2. Upload only the api folder into public_html so the URL ends in /api/index.php. Keep all other files outside the web root. Require HTTPS and disable public directory browsing.
3. Copy config.example.php as lablink-private.php **one level above public_html**. Fill in the provider's DB host, database, user, password and authorized sender address. Never put this file in GitHub or the Flutter app. For a different directory layout, update the require path in api/bootstrap.php.
4. Optional diagnostic on the hosted shell, from the folder containing the private config, run php check-host.php. Open the public API URL in a browser. Expect service LabLink and database true. If you see a server error, check the private PHP error log.
5. For hosted reminders, generate a random secret of at least 32 characters and set `cron_key` in the private file. In cron-job.org, schedule an HTTPS POST to `/api/scheduler.php` every minute with the custom header `X-LabLink-Key` set to that secret and an empty body. Never commit this key. A successful test checks connectivity. Verify delivery in both mailboxes.
6. Alternatively, if your host supports shell cron, run `php /home/ACCOUNT/public_html/api/remind.php` every minute. Choose one scheduler.

The scheduler sends email to both parties. The app also refreshes its reminder list every minute while open. These are email and in-app reminders, without native Android push. A booking made less than one hour ahead becomes eligible immediately. Delivery depends on cron and the mail service. Emails use Beirut time. The phone displays its local time. Set the phone clock automatically.

## 2. Connect your Android phone

Use Flutter 3.50.x with Dart 3.14 or compatible, Android Studio's SDK and Java 17. The source was analyzed on Flutter 3.50.4. On Windows open PowerShell in the extracted LabLink folder. Enable Developer options and USB debugging on your phone and approve the computer on the phone.

    flutter doctor
    .\run-android.ps1

If PowerShell blocks scripts, use these commands directly. Replace PHONE_ID and the sample URL with your actual values.

    cd app
    flutter pub get
    flutter devices
    flutter run -d PHONE_ID --dart-define=API_URL=https://your-host.example/api/index.php

For an installable classroom debug APK run this from app.

    flutter build apk --debug --dart-define=API_URL=https://your-host.example/api/index.php

The debug build is for classroom testing only. Keep the phone connected to the internet. The app intentionally has no offline login.

## 3. Prepare the three panels

Register with real mailboxes you control. Enter the image code, tap Send email code, then enter the new image code and the six-digit code from email. No account is created until verification succeeds. Each image is single use. Email codes expire after ten minutes and five failed attempts.

All accounts begin as students. Keep two student accounts for conflict testing. For two other verified accounts, replace the example addresses in the following commands in the hosted database. Only the trusted database owner assigns staff roles.

    UPDATE users SET role='attendant' WHERE email='staff@example.org';
    UPDATE users SET role='admin' WHERE email='admin@example.org';

Sign out and back in after role changes. Import demo.sql once on a fresh installation after assigning the attendant, or add equipment manually through Inventory. The optional sample creates six items with 30-day windows. No demo password is shipped. When creating inventory, select the opening and closing times and tap Add window before saving.

## 4. Verify before your presentation

- Run php tests/rules.php with PHP CLI. It uses plain arrays. Run flutter analyze and flutter test from app. These checks do not exercise the online server.
- Try a wrong CAPTCHA and an invalid verification code. Confirm that neither creates an account. Sign in, close and reopen the app and verify persistence. Log out and reopen. To simulate expiry on a disposable account, set its sessions.expires to UNIX_TIMESTAMP()-1 on the hosted database and refresh.
- Student A reserves a single 3D printer. Student B should see no printer during that slot. With two phones attempting the last unit simultaneously, confirm exactly one reservation in the ledger. Repeat with adjacent times and verify both are allowed.
- Try reserving a camera as A during the printer loan. The conflicting period should show no options. Use two different students to reserve two oscilloscopes and try three soldering stations in the same A1 bay. Only two more units fit because the shared capacity is four.
- As attendant, try reducing stock below the reserved count, removing a booked window and adding overlapping windows. Each invalid change should fail. Use a separate reservation beginning in two minutes for the live checkout. Refresh at pickup time, check out, then confirm return after physically handing back the item.
- Schedule pickup 65 minutes ahead and return 75 minutes ahead. Check both mailboxes after five and fifteen minutes and verify no duplicate emails on the next cron run. Confirm that a cancelled reservation produces no reminders.
- As admin, inspect staff, equipment and windows, filter the ledger by date, category and bay, and explain the charts. Rankings count reservations, active and returned loans, excluding cancellations and missed pickups.
- Test in airplane mode briefly and reconnect. Refresh the ledger before repeating an action if a network timeout made its outcome uncertain.

## 5. Explain the design

The phone sends JSON to PHP. The server identifies the user from a 24-hour token stored using Android Keystore encryption. Each protected operation checks the server-side role. Student requests that pass all checks are confirmed immediately. The attendant checks items out during the slot. Both borrower and attendant can record hand-back. An overdue loan blocks conflicting pickups until it is returned.

A reservation uses its start time but excludes its end. For every start we add units and for every end we subtract units. The highest running total gives peak demand. Remaining units are the smaller of free item stock and free bay capacity. A matching student conflict returns zero. PHP repeats the check under an InnoDB row lock before inserting. This simple shared lock favors correctness over throughput for a small campus demo. The ledger loads all permitted rows, so a large production deployment would need pagination.

Code map: app/lib/main.dart handles authentication and sessions, panels.dart contains role screens and charts, inventory.dart contains the editor. api/index.php authorizes operations and updates loans, rules.php calculates availability, auth.php verifies credentials, bootstrap.php connects to MySQL, and remind.php handles scheduled email.
