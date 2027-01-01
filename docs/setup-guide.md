# Family book: how to start

## Part 1. Try it on your phone now (no Google setup needed)

1. Get the newest file from the `apk` folder onto your phone, for example **family-book-1.0.7.apk**. It fits nearly all phones from recent years. If the phone says the app can't be installed, use the one that ends in **-old-phones.apk**. The GitHub page is public, so your family can download it there too.
2. Tap the file on the phone. Android asks once if this app may install other apps. Allow it, then tap **Install**. Play Protect may warn that it does not know the developer. That is normal for an app that is not from the Play Store.
3. Open **Family book** and tap **Try it on this phone first**.
4. Type a budget and add a few entries.

The phone needs Android 8 or newer.

**If you installed the app before version 1.0.1:** remove it first, then install this one. The older one had a temporary key, so Android will not update it. What you typed in the older one is lost.

Until you connect Google, your book is only on this phone.

## Part 2. Google setup, once, for the whole family

Only one person does this, on a computer. It lets the app log in with Google and keep your two family sheets. Google's pages for these steps do not ask for a card. If you see a free trial or billing offer, skip it.

### Step 1. Make a project

1. Open https://console.cloud.google.com and log in with the Google account that will be the family admin.
2. Menu > **IAM & Admin** > **Create a Project**.
3. Project name: `Family book`. Click **Create**, and make sure this project is chosen at the top of the page.

### Step 2. Turn on three services

Menu > **APIs & Services** > **Library**. Search for each name, open it and click **Enable**:

- Google Drive API
- Google Sheets API
- Google Picker API

### Step 3. Describe the app to Google

1. Menu > **Google Auth platform** > **Branding** > **Get Started**.
2. App name: `Family book`. Support email: your own. Click **Next**.
3. Audience: choose **External**. Do not choose Personal: then only you could log in, not your family, and it can't be changed later.
4. Contact email: your own. Agree to the policy, then **Continue** and **Create**.
5. Open **Data Access** > **Add or Remove Scopes**. Tick the one that ends in `/auth/drive.file`, then **Save**. It lets the app open only the folder and sheets it made, or sheets that you choose, not the rest of your Drive.
6. Open **Audience**. Under **Test users** click **Add users**, type your own Google address, and **Save**. This lets you log in today. Add each family member the same way until Step 5 is done.

### Step 4. Tell Google which app may log in

1. **Google Auth platform** > **Clients** > **Create Client**.
2. Application type: **Android**. Name: `Family book`.
3. Package name:

   ```
   home.familybook.app
   ```

4. SHA-1 certificate fingerprint (this belongs to your permanent key):

   ```
   91:12:6B:31:48:55:20:0F:7A:E4:02:D1:E1:BB:FF:E4:7A:58:87:4F
   ```

5. Click **Create**. There is nothing to download or copy into the app.

Google can take a few minutes before the login works. While the app is in "Testing", Google may say that it has not checked this app. That is expected; go on with **Continue**.

### Step 5. Publish, so that nobody is logged out every week

In "Testing", Google ends each login after 7 days. Your entries are safe, but everyone has to log in again. Publishing stops that. It does not put the app in the Play Store.

Google wants two small web pages first. They are in the `website` folder of this repository, and GitHub Pages shows them for free:

1. On GitHub open the `family-book` repository > **Settings** > **Pages**. Source: **Deploy from a branch**. Branch: **main** and **/ (root)**. Click **Save**. On a free account this works only while the repository is public. **Never add the key folder or your sheets to it.**
2. After a few minutes, open https://kathiravan348.github.io/family-book/website/ and check that the page shows.
3. Back at Google: **Google Auth platform** > **Branding**. Fill in:
   - Authorized domains: `kathiravan348.github.io`
   - Application home page: `https://kathiravan348.github.io/family-book/website/`
   - Application privacy policy link: `https://kathiravan348.github.io/family-book/website/privacy.html`
   - Leave the logo and the terms link empty.
4. Click **Save**, reload the page, then open **Audience** > **Publish app** and confirm. The status changes to "In production".

You can skip "Verify branding". It is only for showing the app's name and logo on the login page.

## Part 3. Start the family

1. On your phone: **Continue with Google** > **Start a new family**. If you already began on the phone, open the **Family** page and tap **Connect Google**. The app makes a folder "Family book" in your Drive with two sheets in it, "Family budget" and "Kept aside".
2. **Family** page > **Add someone** > type their name and Google address > **Share the family sheets**.
3. On their phone: install the same APK, **Continue with Google** > **Join my family** > **Choose the two sheets**, and choose both.

**Logging in again:** the app looks in your Google Drive for the family's sheets. If it finds one family book, it opens it straight away. If it finds none, it asks you to start or join. If it finds more than one, for example from an earlier trial, it shows them all and you choose. To stop it asking, move the two sheets of the trial to the bin in Google Drive. First make sure they are the trial's.

**The folder in Google Drive:** if you began with an older version, the admin's phone moves the two sheets into the "Family book" folder by itself after the update to 1.0.4. The app shares only the two sheets with the family, and only the admin can share them. Don't share the folder itself: then people can open everything in it. Don't delete it either: the two sheets would go to the bin with it. You may move the folder or the sheets to another place in your Drive.

**Categories:** on the **Family** page tap **Categories** to add, rename or remove a category or sub-category, for expenses and for income. Only an adult can do this, and it changes for the whole family. When you add an expense, tap the category first and then the sub-category.

**Cash:** tap **+**, then **Transfer**, then **Withdraw cash**. It does not use the budget, because it is still your money.

**Money to parents, relatives and friends who are not in the book:** they need no login and no account in the app. You add only their name, once. There are three ways:

| What you do | Where | Budget |
| --- | --- | --- |
| The same amount every month | **Home** > **Planned payments** > **Plan a payment** > **Money for parents or relatives who are not in this book** | Not in the budget |
| Extra money, it does not come back | **+** > **Transfer** > **Give to someone, it does not come back** | Counts as spending. To keep it out, tap **Counts in** and choose **Not in the budget** |
| Extra money, it comes back | **+** > **Transfer** > **Lend to someone, it comes back** | Not in the budget, it is still your money |

Under **They get it** you choose how: in their bank or by UPI, in cash, or you pay a bill or shop for them. For a normal expense such as medicine, choose the person under **Paid for**.

Each person has their own page: **Accounts and income** > tap their name. It shows what you gave them in the last 12 months and this month, what they still owe, and every entry. There you can also give, lend, write down that **They paid back**, or that **They will not pay it back**.

**Planned payments:** on **Home** tap **Planned payments**, then **Plan a payment**. An adult can plan four kinds:

- **Rent, a subscription or a bill.** Type the amount and the day of the month. Choose if you pay it yourselves or by auto debit, how often it repeats, and the first and last month.
- **Money for parents or relatives who are not in this book.** Choose the person, the amount and the day. It leaves your account for good. If they pay it back, choose that under **Comes back**.
- **Money for someone who is in this book.** It goes to their own account in the app each time. It uses the budget only when they spend it. You see this kind only if there is more than one person in the book.
- **A loan or EMI.**

Planned payments are not in the budget. Home shows only how many are open, never an amount. Each payment shows how it stands:

| Sign | Meaning |
| --- | --- |
| Planned | Its day is still to come |
| To pay | You can pay it now |
| In progress | The day of the auto debit is here. Look at your bank, then tap **Yes, it was debited** |
| Late | Its day is over and nobody marked it as paid |
| Paid | Done |

The app can't see your bank. So it never marks a payment as paid by itself, also not an auto debit. Tap the payment, then **I paid it**. If the amount, account or date was another one, choose **Another amount, account or date**. A payment that is still open from last month stays on the list.

If you already add rent or a bill as a normal expense, stop doing that once you plan it. Otherwise it is in the book twice.

**Credit cards and loans:** open **Accounts and income**, tap the card or loan, and choose **Change this card** or **Change this loan**.

- For a card, type the limit, the day the bill comes and the last day to pay. The app adds up each bill from your entries. If the bank's bill says another amount, type that. The app then tells you how much is missing in your entries.
- For a loan, type the monthly payment, its day and the months left. A payment lowers the balance by the whole amount, but the bank also adds interest. So correct the balance when the bank tells you a new one.

**All accounts:** for each loan this page shows only the payment of this month, and whether it is paid. Only what is still to pay is taken off the amount at the top, not the whole loan. A payment of last month that is still open counts too. Tap the loan to see its whole balance. A loan without a monthly payment takes nothing off, so type its monthly payment.

**After an update:** the app adds the new tabs and columns to the "Kept aside" sheet by itself. In 1.0.6 that is the tab "Planned payments", and in 1.0.7 a few columns in it. Update every phone in the family. A phone with an older version keeps working, but it does not show who gets the money, and before 1.0.6 it shows no planned payments at all.

Please don't rename the columns in the sheets or delete rows. Changing an amount by hand is fine; the app follows it.

## Part 4. Entries by voice with Gemini (only if you want it)

You tell Gemini what you spent, it writes a line in your Google Tasks, and the app shows it under **Waiting for your OK**. Nothing counts until you tap **Save** in the app. It costs nothing extra.

### Once, by the admin, on a computer

1. Open https://console.cloud.google.com and choose the project `Family book`.
2. Menu > **APIs & Services** > **Library**. Search for `Google Tasks API`, open it and click **Enable**.
3. **Google Auth platform** > **Data Access** > **Add or Remove Scopes**. Tick the one that ends in `/auth/tasks.readonly`, then **Update** and **Save**. Take the one with `readonly`: it lets the app look at tasks, never change them.
4. If you published the privacy page (Part 2, Step 5), nothing more is needed: the page already names Google Tasks.

### Each person who wants to use it

1. In the Gemini app, put the rules from `docs/gemini-family-budget-rules.txt` in your skill. If you made the skill before, replace the whole text with the newest one. **Google Workspace** must be connected in Gemini.
2. In Family book: **Family** page > turn on **Entries from Gemini** > **Go on**, and allow it. Google may first show a page that says it has not checked this app. It is your own app: tap **Advanced** or **Continue** to go on.
3. Tell Gemini, for example: "Add 640, vegetables, cash". Say "yes" when it reads the entry back.
4. Open Family book. Home says "1 entry waits for your OK". Tap it, look at it, and choose **Save**, **Change** or **Don't add**.

**Good to know**

- Google lets the app view all tasks of the person who turned this on. The app keeps only the lines that begin with `FB |` while it is open, and passes over all others. The rest of the family is not asked anything.
- The app can't tick off a task. Do that yourself in Google Tasks, now or later. The app never adds the same task twice.
- Tick it off only after you save it in the app. The app does not show ticked tasks.
- If Gemini writes a category or an account that the app does not know, the app asks you to choose. It does not guess.
- Gemini adds only expenses. Income, cash withdrawals and lending you type in the app.
- If the note says "for" and the name of someone outside the book, such as "for Mom", the entry also shows on their page.
- After you log out and in again, turn it on again.

## Part 5. The web version, for laptops and iPhones (only if you want it)

It opens the same family book in a browser. It is free on GitHub Pages and needs no server. The Android app stays the main one: start the family and invite people there. The web version can only open a family book that exists already.

### Once, by the admin, on a computer

GitHub Pages must be on for the `family-book` repository, from the branch **main** and the folder **/ (root)**. For that on a free account the repository is public. Your family's data is never in it: that stays in your two Google Sheets.

1. Open https://console.cloud.google.com and choose the project `Family book`. It must be the same project, so that the web version may open the same sheets.
2. **Google Auth platform** > **Clients** > **Create Client**. Application type: **Web application**. Name: `Family book web`.
3. Under **Authorized JavaScript origins** click **Add URI** and type only the first part of the site's address, with no `/` at the end: `https://kathiravan348.github.io`. Leave the redirect URIs empty. Click **Create**.
4. Copy the **Client ID**. It ends in `.apps.googleusercontent.com`. Paste it in the file `web-settings.json`, between the quotes after `GOOGLE_CLIENT_ID`. Do not copy the client secret anywhere; the app does not need it.
5. Only for people who join their family in the browser and never used the Android app: **APIs & Services** > **Credentials** > **Create credentials** > **API key**. Under application restrictions choose **Websites** and add `https://kathiravan348.github.io/*`. Under API restrictions choose only **Google Picker API**. Paste the key after `GOOGLE_PICKER_KEY` in the same file.
6. Double-click `tools/build-web.cmd`. It makes the folder `app`.
7. Commit the folder `app` and push it to **main**. After a few minutes it is online.
8. Open https://kathiravan348.github.io/family-book/app/ and log in.

The client ID and the key can be seen by anyone who looks into the page. That is normal. Google accepts them only from your own address, which is why steps 3 and 5 matter. GitHub may send you a mail about the key for the same reason.

After an update of the app do steps 6 and 7 again.

### Each person

1. Open the address and tap **Continue with Google**. Use the Google account that the family sheets are shared with.
2. Choose how to protect the browser:
   - **Your own computer or phone:** choose a PIN or password. The book is kept in this browser scrambled, and it locks after 5 minutes without a touch.
   - **A shared computer:** nothing is kept. Closing or reloading the page logs you out of the book. Also log out of Google in that browser.

### Who can see what

- Anyone with the address can open the login page. It asks search engines not to list it, but it is not secret.
- Only someone whose Google account has the two sheets **and** is in your family list can open the book. Everyone else sees "No family book was found".
- The PIN protects the copy in the browser. It does not protect your Google account. If Google is still logged in on that computer, someone who uses it can tap **I forgot the PIN** and log in, or open the sheets in Google Drive. So lock the computer itself when you leave it.
- A longer PIN or a password is safer than six numbers.
- Everyone should turn on 2-Step Verification for their Google account: https://myaccount.google.com/security

### What is different from the Android app

- Google ends each login in a browser after about an hour. Home then says **Tap to update**. Tap it, and it goes on.
- To open the page you need the internet. If the internet goes away while it is open, go on typing and keep the page open. With a PIN, entries that were not sent yet also wait for you after you close the page. On a shared computer they would be lost.
- If someone clears the browser's data, entries that were not sent yet are lost. Everything else is in the family sheets.
- It opens in one tab at a time.

## If something goes wrong

- **Web: "The browser did not open Google's window":** allow pop-ups for the page, then tap again.
- **Web: Google says `origin_mismatch`, or the login closes at once:** the address in Part 5, step 3 is not exactly your site's address, or Google needs a few more minutes.
- **Web: "Google does not know this app yet":** `web-settings.json` was still empty when the web version was made.
- **Web: the list of sheets shows an error 403:** reload the page, then check the key in Part 5, step 5.

- **Login closes or shows an error:** the app is older than version 1.0.1, the package name or SHA-1 in step 4 does not match, or one of the three services is not enabled.
- **A family member can't see the two sheets:** check that you shared with the same Google address they log in with.
- **"Entries from Gemini can't be read":** tap it to see why. If Google Tasks is not turned on for the app, do the admin's steps in Part 4.
- **Gemini says it added the entry, but the app shows nothing:** open Google Tasks and look for a task that begins with `FB |`. If it is not there, Gemini did not write it: check the rules in your skill. If it is there and not ticked off, tap **Look again** in the app.
- Send me the words the app shows on the screen, and I can find the cause.

## Keep the key safe

The app's permanent key is in the folder `C:\dev\family-book-key`. Copy the whole folder to a safe place, for example a USB stick you keep at home. Without it the app can't be updated any more. Don't send it to anyone; your family needs only the APK.

## Good to know for later

In 2027 Google plans to let phones everywhere install only apps from developers it has checked. It says there will be a free account for people who share an app with family (up to 50 phones, no government ID). The permanent key is needed for that too.
