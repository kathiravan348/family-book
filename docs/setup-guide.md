# Family book: how to start

## Part 1. Try it on your phone now (no Google setup needed)

1. Get the newest file from the `apk` folder onto your phone, for example **family-book-1.0.4.apk**. It fits nearly all phones from recent years. If the phone says the app can't be installed, use the one that ends in **-old-phones.apk**. The GitHub page is private, so only you can download there. Send the file to your family yourself, for example through Google Drive.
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

Google wants two small web pages first. They are ready in the `website` folder: `index.html` and `privacy.html`. A free GitHub site is enough:

1. Make a free account at https://github.com, or log in. The user name becomes part of a public web address, so choose one without private details.
2. **New repository**. Name: `family-book-site`. Choose **Public**. Click **Create repository**. This is a second one, only for the two pages. Keep `family-book`, which holds the app, private.
3. Click **uploading an existing file** and drop in only `index.html` and `privacy.html`. Click **Commit changes**. **Never upload the key folder or your sheets.**
4. **Settings** > **Pages**. Source: **Deploy from a branch**. Branch: **main** and **/ (root)**. Click **Save**.
5. After a few minutes, open `https://YOUR-NAME.github.io/family-book-site/` and check that the page shows.
6. Back at Google: **Google Auth platform** > **Branding**. Fill in, with your own GitHub name:
   - Authorized domains: `YOUR-NAME.github.io`
   - Application home page: `https://YOUR-NAME.github.io/family-book-site/`
   - Application privacy policy link: `https://YOUR-NAME.github.io/family-book-site/privacy.html`
   - Leave the logo and the terms link empty.
7. Click **Save**, reload the page, then open **Audience** > **Publish app** and confirm. The status changes to "In production".

You can skip "Verify branding". It is only for showing the app's name and logo on the login page.

## Part 3. Start the family

1. On your phone: **Continue with Google** > **Start a new family**. If you already began on the phone, open the **Family** page and tap **Connect Google**. The app makes a folder "Family book" in your Drive with two sheets in it, "Family budget" and "Kept aside".
2. **Family** page > **Add someone** > type their name and Google address > **Share the family sheets**.
3. On their phone: install the same APK, **Continue with Google** > **Join my family** > **Choose the two sheets**, and choose both.

**Logging in again:** the app looks in your Google Drive for the family's sheets. If it finds one family book, it opens it straight away. If it finds none, it asks you to start or join. If it finds more than one, for example from an earlier trial, it shows them all and you choose. To stop it asking, move the two sheets of the trial to the bin in Google Drive. First make sure they are the trial's.

**The folder in Google Drive:** if you began with an older version, the admin's phone moves the two sheets into the "Family book" folder by itself after the update to 1.0.4. The app shares only the two sheets with the family, and only the admin can share them. Don't share the folder itself: then people can open everything in it. Don't delete it either: the two sheets would go to the bin with it. You may move the folder or the sheets to another place in your Drive.

**Categories:** on the **Family** page tap **Categories** to add, rename or remove a category or sub-category, for expenses and for income. Only an adult can do this, and it changes for the whole family. When you add an expense, tap the category first and then the sub-category.

**Money to someone, and cash:** tap **+**, then **Transfer**, and choose what it is. Withdrawing cash and lending do not use the budget, because it is still your money. Money given for good counts as spending. If someone will not pay back, open **Accounts and income**, tap their name and choose **They will not pay it back**.

Please don't rename the columns in the sheets or delete rows. Changing an amount by hand is fine; the app follows it.

## If something goes wrong

- **Login closes or shows an error:** the app is older than version 1.0.1, the package name or SHA-1 in step 4 does not match, or one of the three services is not enabled.
- **A family member can't see the two sheets:** check that you shared with the same Google address they log in with.
- Send me the words the app shows on the screen, and I can find the cause.

## Keep the key safe

The app's permanent key is in the folder `C:\dev\family-book-key`. Copy the whole folder to a safe place, for example a USB stick you keep at home. Without it the app can't be updated any more. Don't send it to anyone; your family needs only the APK.

## Good to know for later

In 2027 Google plans to let phones everywhere install only apps from developers it has checked. It says there will be a free account for people who share an app with family (up to 50 phones, no government ID). The permanent key is needed for that too.
