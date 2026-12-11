Add a "My Apps & Games" section to my portfolio, with a page for my first game, Masala Pour, plus its Privacy Policy and Terms pages. These are my own products, published under my name, so they belong on my own domain.

## What to build

1. **A "My Apps & Games" section** on the home page (and in the nav), showing product cards. Masala Pour is the first card; make it easy to add more later (keep the product data in one list/file).
2. **A product page for Masala Pour** at `/apps/masala-pour`:
   - Hero with the app icon, name, one-line pitch and a "Get it on Google Play" button (link: https://play.google.com/store/apps/details?id=com.masalapour.app). Add an "App Store — coming soon" badge, greyed out.
   - Short description, feature list, 2–3 screenshots, and links to Privacy Policy, Terms and support email.
   - Style: warm and playful to match the game (deep purple background #2A0F45 → #4A1A6E, golden-orange accents #FFB627 / #FF8C1A, rounded cards), but still consistent with the rest of my portfolio.
3. **Privacy Policy** at `/apps/masala-pour/privacy`.
4. **Terms of Service** at `/apps/masala-pour/terms`.
5. **app-ads.txt at the root of the domain** (`https://<my-domain>/app-ads.txt`), exactly this one line:
   `google.com, pub-3057737353829307, DIRECT, f08c47fec0942fa0`
   AdMob reads it from the root of the developer website listed in Google Play, so it must be at the root, not under /apps.
6. Clean, readable legal pages: good typography, table of contents, "Last updated" date, mobile-friendly. Pages must be plain public URLs (no login, no redirects through other sites).

## Reference material (on this Mac)

- Current Privacy Policy (start from this, update it with the points below):
  `/Users/apple/Documents/watergame/hosting/public/privacy.html`
- Current Terms of Service: `/Users/apple/Documents/watergame/hosting/public/terms.html`
- Current styles of those pages: `/Users/apple/Documents/watergame/hosting/public/styles.css`
- App icon: `/Users/apple/Documents/watergame/assets/images/app_icon.png`
- Logo: `/Users/apple/Documents/watergame/assets/images/app_logo.png`
- Gameplay image: `/Users/apple/Documents/watergame/design/stream_preview.png`
- Only read these files; don't change anything in the watergame folder.

## About the game

- **Name:** Masala Pour
- **Developer / studio name:** Spice Studio (use my name too, as it's my portfolio)
- **Pitch:** A cosy spice-sorting puzzle: pour colourful masalas between jars until every jar holds one spice.
- **Platforms:** Android (Google Play, package `com.masalapour.app`); iOS coming later.
- **Support email:** supportspicestudio@gmail.com
- **Features:** hundreds of hand-tuned levels across themed chapters (Saffron Street and more); a daily challenge and daily login rewards; timed "beat the clock" levels (can be switched off in Settings); mystery layers for an extra challenge; hints, undo and an extra jar when stuck; calm animated backgrounds (monsoon rain, garden, night) with a little stream behind the jars; optional Google sign-in to keep progress across phones; cloud backup of progress; colour-blind friendly symbols on every spice.

## What the Privacy Policy must cover (accurate for the current app)

- **Ads:** Google AdMob shows banner, interstitial and rewarded ads. AdMob may use the advertising ID and device information for ads and measurement. Players in the EEA, UK and Switzerland are asked for consent with Google's consent message; US players get a "do not sell or share" option. Players can change their choice at any time in Settings → Privacy options.
- **In-app purchase:** "Remove ads" one-time purchase through Google Play. Payments are handled by Google; we never see card details.
- **Cloud backup (Firebase):** each install signs in anonymously (Firebase Authentication). Progress (levels, stars, coins, settings, platform) is saved in Google Cloud Firestore under a one-way hashed device key, so it can be restored after reinstalling. No name or contact details are in the backup.
- **Optional Google sign-in (and Apple sign-in on iPhone later):** if the player chooses to sign in, Firebase Authentication receives their account ID, name and email from Google/Apple, and progress is also saved under that account so it can be restored on another phone. Signing in is optional; the game works fully without it.
- **Analytics:** Firebase Analytics for anonymous usage (levels played, completions, which features are used) to improve the game.
- **Crash reports:** Firebase Crashlytics collects crash logs and device info to fix bugs.
- **Ratings:** the game may show Google Play's in-app review prompt; the review goes to Google Play, not to us.
- **What we don't collect:** no location, contacts, photos, microphone or camera; we don't sell personal data.
- **Children:** the game is not directed at children under 13 and we don't knowingly collect their data. Use the same wording as in the current policy.
- **Data deletion:** players can email supportspicestudio@gmail.com to delete their cloud backup and account data; we respond within 30 days. (Google Play also needs a deletion URL. Add a short section with the id `#delete-data` that I can link to.)
- **Third parties and their policies:** Google AdMob, Google Play, Firebase (Authentication, Firestore, Analytics, Crashlytics), with links to Google's privacy policy.
- **Contact:** supportspicestudio@gmail.com. Set "Last updated" to today's date.

## Terms

Keep the current Terms, but update the developer name and links to the new URLs, and mention the optional sign-in and the "Remove ads" purchase.

## When it's live

Give me the final URLs for the Privacy Policy, Terms, the deletion section and app-ads.txt, and confirm each opens without login. I'll put them in the game, Google Play Console and AdMob.
