# Context: redesign the Masala Pour website (simple + polished)

## What this is
- **Masala Pour** is a casual color-sort puzzle game (Flutter, Android first, iOS later) by **Spice Studio Dev**. Players pour layers of colored spice powder (turmeric, chili, cardamom, saffron, rose, etc.) between glass jars until each jar holds one spice. 300 levels, 12 themed chapters, a Daily Challenge, optional rewarded ads (no forced ads).
- Package / bundle ID: `com.masalapour.app`
- The website is a **small static site on Firebase Hosting** (project `masala-pour-game`), live at **https://masala-pour-game.web.app**. It exists mainly so Google Play and AdMob have a developer website, a privacy policy and terms. It is not a marketing site.

## Files (repo: `hosting/public/`, deploy: `firebase deploy --only hosting` from repo root)
- `index.html`: landing page. Currently a "Legal" hub: header, hero with package-name and email chips, two cards linking to Privacy and Terms, footer.
- `privacy.html` (~280 lines) and `terms.html` (~245 lines): long legal documents with numbered `h2` sections. **Keep their wording exactly as is.** Only restyle.
- `styles.css` (~370 lines): shared styles. Purple gradient background, Fraunces serif headings, Source Sans 3 body, sticky blurred header, cards.
- `app-ads.txt`: **must stay at the site root, unchanged** (AdMob verification). Do not delete, rename or reformat.
- `firebase.json` (repo root): rewrites `/privacy` → `/privacy.html` and `/terms` → `/terms.html`. **These URLs are used inside the app and in Play Console, so they must keep working.**

## The problem
The current page looks bad and over-built: a "Legal" page pretending to be a home page, chips showing a package name, generic serif font that doesn't match the game, too many effects (sticky blurred header, several radial gradients, card hover states). It should feel like the game, and be as simple as possible.

## What I want
A **single, calm, polished landing page** plus clean, readable legal pages.

Landing page (`index.html`), top to bottom, nothing more:
1. App icon (rounded square) + **"Masala Pour"** + one short line: "A cozy spice-sorting puzzle." (or similar)
2. One sentence about the game.
3. A **"Coming soon on Google Play"** badge/button (later this becomes the real Play Store link: `https://play.google.com/store/apps/details?id=com.masalapour.app`). Keep it easy to swap.
4. Footer: Privacy · Terms · contact email (use the one already on the current page) · © 2026 Spice Studio Dev.

Legal pages: same footer, a small "← Masala Pour" link back home at the top, comfortable reading width (~680px), clear headings, good line height. Text unchanged.

## Style rules
- Match the game's look: deep purple background `#1a0633` → `#3b0f6b` (one simple gradient), warm cream text `#fff8e7`, muted lavender `#cdb8e8`, gold accent `#ffc400`, green call-to-action `#43a047`.
- One font family, rounded and friendly (e.g. **Nunito** or **Baloo 2** from Google Fonts, or the system font stack). No serif.
- No sticky header, no blur, no chips, no cards grid, no animations beyond a subtle hover.
- Mobile first. Must look right at 360px wide and on desktop (content centered, max ~560px on the landing page).
- Plain HTML + one CSS file. No frameworks, no JavaScript, no build step. Keep total CSS small (ideally under ~120 lines).
- Accessible: real text (not images of text), alt text on the icon, sufficient contrast, visible focus styles.
- Add basic meta: title "Masala Pour – Spice Color Puzzle", description, theme-color `#3b0f6b`, favicon from the app icon, Open Graph title/description/image.

## Assets available
- App icon and logo are in the Flutter project at `assets/images/app_icon.png` and `assets/images/app_logo.png` (the logo is the "Masala Pour" wordmark with a striped spice jar). Copy what's needed into `hosting/public/` (e.g. `icon.png`, `logo.png`). Optimize size if large.

## Done means
- Landing page, privacy and terms all restyled with one small shared CSS file.
- `/`, `/privacy`, `/terms` and `/app-ads.txt` all load (check locally with `firebase serve --only hosting` or by opening the files).
- Screenshot at 360px and desktop width before deploying; ask me before running `firebase deploy`.
