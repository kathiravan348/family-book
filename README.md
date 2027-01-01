# Family book

One money book for the whole family. Everyone logs in with their own Google
account and types in their own spending and income. The data is kept in two
Google Sheets, in one folder in the admin's own Drive. There is no server.

## Get the app

Newest version: **1.0.7**. Open the file here and tap the download button.

| File | For |
| --- | --- |
| [family-book-1.0.7.apk](apk/family-book-1.0.7.apk) | Nearly all phones from recent years |
| [family-book-1.0.7-old-phones.apk](apk/family-book-1.0.7-old-phones.apk) | Only if the phone says the first one can't be installed |

Android 8 or newer. It installs over every version from 1.0.1 on and keeps your
data. Update every phone in the family, so that all of them show the same.
First time? Follow the [setup guide](docs/setup-guide.md).

There is also a web version for laptops and iPhones, for people who are already
in the family book: https://kathiravan348.github.io/family-book/app/. More in
[Part 5 of the guide](docs/setup-guide.md#part-5-the-web-version-for-laptops-and-iphones-only-if-you-want-it).

## What changed

- **Web version** (the Android app stays at 1.0.7) The same book in a browser,
  from a free GitHub page. It only opens a family book that exists already, for
  people in the family list. Each browser has its own PIN and keeps only a
  scrambled copy, or nothing at all on a shared computer. It locks after 5
  minutes without a touch.
- **1.0.7** Money for people who are family but not in the book, such as parents
  and relatives. Plan it for every month, give extra money for good, or lend it.
  Each person has a page with all they got and what they still owe. The page
  "All accounts" shows of each loan only this month's payment and whether it is
  paid, and takes only what is still to pay off the amount at the top.
- **1.0.6** Planned payments: rent, subscriptions, bills, EMIs and money for
  someone in the family, each with an amount and a date. The app shows which are
  planned, in progress, late or paid. They are not in the budget. A credit card
  shows its limit, what is used, the bill, what is paid and the next bill in
  progress. A loan shows its balance, the monthly payment and the months left.
  Cards, loans and planned payments can be paid by auto debit. The "Kept aside"
  sheet gets a new tab and new columns by itself.
- **1.0.5** Expenses you tell Gemini show in the app under "Waiting for your OK",
  with Save, Change and Don't add. Nothing counts until you save it. It is off
  until you turn it on, and needs a short setup:
  [Part 4 of the guide](docs/setup-guide.md#part-4-entries-by-voice-with-gemini-only-if-you-want-it).
- **1.0.4** The two sheets are kept in a "Family book" folder in the admin's
  Google Drive. Only the sheets are shared, not the folder, and only the admin
  can share them.
- **1.0.3** More categories for expenses and income. Expense categories have
  sub-categories. You can add, rename and remove them all. Home shows a chart
  of spending by category that opens to the sub-categories, or the latest
  spending. A transfer can be a cash withdrawal, money lent, money paid back or
  money given for good.
- **1.0.2** After login the app finds the family's sheets by itself and opens
  them. It asks only if it finds none, or more than one.
- **1.0.1** First version with the permanent key.

## What is where

- `apk/` the newest app
- `app/` the web version, built. Don't change it by hand
- `docs/` the setup guide, and the rules for Gemini
- `website/` two small pages Google wants before the login can be published
- `tools/` starts the virtual phone on the computer, and makes the web version
- `web/` the page that the web version opens in, and `web-settings.json` its Google client ID
- `lib/records.dart` what is saved, and the columns of the two Google Sheets
- `lib/categories.dart` the categories every book starts with
- `lib/family.dart` totals, and who may change what
- `lib/dues.dart` card bills, loan payments and planned payments, and how each one stands
- `lib/store.dart` the copy on the phone (Drift)
- `lib/browser/` only for the web version: the scrambled copy, the PIN lock, and Google's
  login and file picker in a browser
- `lib/google.dart`, `lib/sync.dart` the two family sheets, and looking at Google Tasks
- `lib/gemini.dart` reads the lines that Gemini wrote in Google Tasks
- `lib/ui/` the screens
- `android/.../MainActivity.kt` Google login and Google's file picker

## Make a new web version

`tools/build-web.cmd` makes the folder `app`. It goes online when it is pushed to
`main`, at https://kathiravan348.github.io/family-book/app/. To try
the pages without Google:
`flutter build web -t test/web_trial.dart -o build/web-trial`. Never upload that one.

## Make a new version

1. Raise the number in `pubspec.yaml`, both parts: `1.0.8+9`.
2. `flutter test` (set `PICTURES` to a folder to also save pictures of the screens).
3. Build, and put each result in `apk/` under its version name:
   - `flutter build apk --release --target-platform android-arm64`
   - `flutter build apk --release --target-platform android-arm,android-arm64` (old phones)

A release build is signed with the family's own key, which is **not** in this
project and must never be added: `C:/dev/family-book-key`, or the folder named in
`FAMILY_BOOK_KEY`. Without it the build stops.

After changing the tables in `lib/store.dart`, run `dart run build_runner build`.
