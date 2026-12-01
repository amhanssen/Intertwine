# Intertwine: notes for Claude

Read this first. It's written for a new chat picking up where the last one left off.

## About the person

Amanda is a design student (MassArt, *Everyday Enhancements*, Module 3). She designs in Figma and is new to coding, Git and terminals.
- Explain in plain, short steps. Give direct links and exact button names. One step at a time when she's stuck.
- She uses **GitHub Desktop** to push. The terminal here is not signed in to GitHub, so `git push` fails: commit locally, then ask her to click **Push origin** in GitHub Desktop (Current Branch: **main**).
- She may use the iOS Simulator at the same time. **Ask before tapping in the simulator.** (Once our taps collided and replaced a test wedding.)
- Ask before pushing, publishing, or anything with her accounts. Never ask her for passwords, the Supabase secret key or the database password.

## What Intertwine is

One wedding, in one place. **The couple side is an iPhone app; the guest side is a website.** Guests open a personal invite link; no app or account needed.

- **iOS app** (SwiftUI, `Intertwine.xcodeproj`, iOS 17+): onboarding, couple tabs (Home, Events, Guests, Registry, Planning), a guest preview, and a Mia & Ryan demo.
- **Guest website** (`guest-site/`, plain HTML/CSS/JS, no build step): Home, RSVP, Schedule, event pages, What to Wear, Details, Registry, Ask the couple. Live at **https://amhanssen.github.io/Intertwine/** (demo link: `?invite=demo-rosa`). Published by `.github/workflows/guest-site.yml` when `main` is pushed.
- **Couple website** (`guest-site/couple.html`, `couple.js`, `couple-data.js`): the couple side for people without the app, at https://amandahanssen.com/Intertwine/couple.html. Same account and wedding as the app (the newest wedding the user owns). It talks to the tables directly. Up to build 2 the app re-uploads all its rows after a change on the phone, so something deleted on the website can come back; from build 3 it sends only changed rows (see How the app syncs).
- **Database**: Supabase project `nhdfuarjvwoeghgyxtvw` (https://nhdfuarjvwoeghgyxtvw.supabase.co). Setup is `supabase/schema.sql`; Amanda runs it in the Supabase SQL Editor (it's safe to re-run). Guests only reach it through the `guest_` functions (`guest_view`, `guest_rsvp`, `guest_ask`, `guest_give`, `guest_ungive`) with their invite code; couples sign in and row-level security limits them to their own wedding. The publishable key in the code is meant to be public.
- **Design**: Figma file *Everyday enhancements module 3* (file key `GcfFAJunr96orm0j8ebEBn`), page **Site Map · Brand pass** (her current designs). Colors and spacing come from `design-tokens.json`. Headings: Elido on the web through Amanda's Adobe Fonts web project `irh6oge` (on a trial; falls back to Alegreya Sans); the app bundles Alegreya Sans (`Intertwine/Fonts`, loaded by `Typo` in `Tokens.swift`) until there's an Elido app license; don't add the trial files (public repo). Brand assets: the script monogram (`guest-site/images/logo-*.svg` from her Illustrator files; share card `share.jpg` and home-screen icons are the cream logo on slate) plus sample photos (`Assets.xcassets/Brand`, `guest-site/images`).

## How the app syncs

- `Model/Supabase.swift`: sign-in (email + password, session in the Keychain) and REST calls. No packages.
- `Model/Sync.swift`: maps app data to tables. Upload the couple's rows, then download everything (that's how RSVPs and questions from the website arrive).
- `Model/AppStore.swift`: couple changes go through `coupleChange`, which saves on the phone and then syncs. Sync also runs when the app opens and on pull-to-refresh (Home, Guests).
- Photos: picked photos are uploaded once to the public Storage bucket `photos` (folder = wedding id) and their address is saved in `photo_url`; the website shows them from there. Photos picked on the other phone are downloaded during sync into Caches (`PhotoStore.download`) and shown from `remotePhotoURL`.
- Registry: `registry_items` (a fund's `price` is its goal), `registry_gifts` (who gave what; guests add them on the website, the couple ticks thank-yous), `registry_links` (other stores). App screens in `Couple/Registry.swift` (CR1–CR4).
- `Model/Reminders.swift`: phone reminders the day before RSVPs are due and 2 hours before each event. iOS asks permission the first time an event is published.
- Counts in text use `Format.noun(count, "guest")` so 1 reads "1 guest".
- Only changed rows upload (build 3): `AppData.synced` is the copy the phone and database last agreed on. A row changed in both places: the phone's whole row wins. A row changed on the phone but deleted on the website comes back. Data from build 2 has no copy until its first sync, so if changes are waiting, that one upload sends everything. A guest's link is held back until `isOnline(guest)`.
- Sign-in (build 3): refreshing runs in its own task with background time, so leaving a screen can't cancel it. An ended sign-in keeps the data and shows **Sign in again** (`SignInAgainSheet`, same account only). Signing out warns about unsynced changes.
- Demo and "set up on this phone only" weddings never sync. A phone-only wedding can go online via the settings menu (the gear on Home) → **Share with guests online**.

## Status (as of Oct 20, 2026)

Done and committed on `main`:
- Brand pass, onboarding (O1–O6), guest website and couple app, all connected to Supabase.
- Mood boards (Nov 2026): couples add up to 9 photos (`events.mood_photos`) and a Pinterest board link (`events.mood_link`) in step 3 of the event form on the couple website, or start from a ready-made board (Garden party, Black tie, Beach, Rustic barn, Cocktail: free Unsplash photos in `guest-site/images/moods`, credits in `CREDITS.md` there) or take the "Not sure?" 3-question quiz (place, time, how dressy → one of those styles; `moodQuiz` in `couple.js`); guests see them with the dress code, with a live board preview for full pinterest.com addresses (short pin.it links only get a button). Add to calendar makes a real .ics file on tap (works on iPhone).
- Planning tab on the couple website (Nov 2026, from class feedback): a to-do list (`tasks`, optional due date, starter checklist counted back from the wedding date; overdue/due-in-2-weeks show on Home) and vendors (`vendors`: category, contact, phone, email, website, notes, with Call/Text/Email buttons). Couple-only, guests never see it. To-dos and vendors can be linked to one event (`event_id`, optional); each event page shows its vendors and to-dos with quick add. Database set up and tested live with her account (Nov 19, 2026).
- App caught up with the website (Nov 30, 2026): Planning tab (`Couple/PlanningView.swift`, lists and rules in `Model/Planning.swift`), mood boards and quiz (`Shared/MoodBoard.swift`), event suggestions, unpublish, edit/remove a guest, paste a guest list. To-dos, vendors and mood boards only upload when changed on the phone (`changedTaskIDs`, `changedVendorIDs`, `changedMoodIDs`), so old copies don't undo website changes. Built and checked by screenshot with demo data; to-dos, vendors and mood boards have since been tested syncing with her real account. A second pass the same day matched the rest: Home (big countdown with Move photo, next event, thank-yous, other stores, wedding details, guest questions), event page with every guest's reply, guest pages (`Couple/GuestDetail.swift`, `Couple/CoupleHomePages.swift`), contacts-file import (`Model/ContactsFile.swift`), forgot password (the email link opens the website). The couple photo's position is saved as `#pos=x,y` on `photo_url`. Still website only: live Pinterest preview, one-page RSVP to every event.
- Photos on the website, the full registry (app CR1–CR4, website GD2 with "I'll get this" and cash funds), reminders, add-to-calendar (file + Google), Apple/Google Maps, link previews (`guest-site/images/share.jpg`).

**Tested with her real account on her iPhone (Nov 30, 2026, reported by Amanda):** sign in, guest added in the app → website, RSVP on the website → app, registry "I'll get this" and event photos. Photos and the registry work online. To-dos: adding and deleting sync both ways between the app (build 2) and the couple website (reported by Amanda the same day). An earlier first try, "Phone test", was on neither the phone nor the website; cause unknown, probably never added. Vendors (added in the app, edited and removed on the website) and mood boards (made in the app with a ready-made board and one photo, a photo removed on the website) also sync, and deleting a draft event in the app removed it from the website. Not yet tested: deleting guests and registry items, removing a vendor in the app, deleting an event on the website.

**Apple (Nov 30, 2026):** she has the paid Apple Developer Program on her personal Apple Account, team `79XL8TP8CQ`. App ID is `com.amandahanssen.intertwine` (was `edu.massart.intertwine`); the explicit ID is registered. The App Store Connect app is **Intertwine Weddings** (plain "Intertwine" was taken; app 6841235747, SKU `intertwine-ios`). **TestFlight works:** version 0.1 build 1 was uploaded Nov 30, 2026, and Amanda reported it installed and works on her iPhone. She is the only tester, in the internal group **Amanda** (automatic distribution). Each build lasts 90 days, so build 1 stops working around Feb 28, 2027. Build 0.1 (2), with account deletion, was uploaded Nov 30, 2026 (Amanda reported the same day that it works on her iPhone). For the next one, raise `CURRENT_PROJECT_VERSION`, archive, then `xcodebuild -exportArchive` with method `app-store-connect`, destination `upload` (ask first). Added `PrivacyInfo.xcprivacy` (update it if the app collects new kinds of data) and the encryption answer.

**Account deletion (Nov 30, 2026):** built in the app (Home and the settings menu (the gear on Home) → **Delete account**, `DeleteAccountSheet`, `AppStore.deleteAccount`): password check, photos removed through Storage, then the `delete_account` database function. Build 0.1 (1) doesn't have it. The SQL has been run in Supabase. Tested live Nov 30, 2026 with a throwaway account in the simulator (one wedding, guest, draft event with photo): afterwards the invite link found nothing, the photo was gone and the app was back at the start screen. Failure cases were tested only against a fake server. Test with a throwaway account only. Not on the couple website.

**Confirm email is off** in Supabase (seen in its public settings, Nov 30, 2026: `mailer_autoconfirm` is true), so new accounts sign in right away without proving they own the address. Password reset works (reported by Amanda, Dec 1, 2026; she didn't say whose account it was tested with).

**Build 3 fixes (written Nov 30, 2026; uploaded to TestFlight as 0.1 (3) on Dec 1, 2026; also has the gear-with-heart settings icon, the popup fix and the privacy links; not yet tested on her phone):** Amanda's phone got "Invalid Refresh Token: Refresh Token Not Found", and a guest added from Contacts stayed only on the phone, so that link said "We couldn't find your invite". Recovered by adding the guest on the website and signing in again (reported by Amanda). Fixes: the two build 3 items above. 21 checks passed in a simulator against a **fake server** only (not real Supabase, not a throwaway account, not a phone). Build 2's code, with a renewal cut off midway, gave the same error on the fake server; that isn't proof it's what happened on the phone. Build 0.1 (2) was in Apple's external TestFlight review at the time; leave it there. Public link, once approved: https://testflight.apple.com/join/dHPVWVt7

**Guest deletion (Dec 1, 2026):** Amanda deleted a test guest in the app (build 3 code, real account, probably the simulator rather than her phone); it was gone from the couple website after a reload. Its old invite link wasn't checked.

**Popups (Dec 1, 2026):** iOS 26+ points a `confirmationDialog` at the view it's attached to, so attach it to its button, not the whole screen. Eight were moved; checked in a throwaway simulator with demo data.

**Guest site:** invites no longer get stuck when an event has no Reply by date (commit a2ce056).

## Next steps (in rough order)

1. A friend's sign-up worked on the couple website (reported by Amanda, Nov 30, 2026), but no email was involved because Confirm email is off. Next: external testing with a public link (she has the text to paste). App Store (unlisted) later; that needs a privacy policy and a support page: they're `guest-site/privacy.html` and `support.html` (Dec 1, 2026). Support email: `reidlinmaedesigns@gmail.com` (Amanda's choice). She approved the wording. The app links to the policy (Dec 1, 2026, for build 3) in the settings menu (the gear on Home), on Create account and on Share with guests online; checked by screenshot, and Amanda reported it opens (Dec 1, 2026). The websites link to it too: at the bottom of every guest page, and on the couple website’s sign-in and create account pages. Keep the policy true when data handling changes. The App Store page text is drafted in `app-store-listing.md` (Dec 1, 2026; she approved the wording). Her privacy choices (Dec 1, 2026): Contacts yes, Other Financial Info no; `PrivacyInfo.xcprivacy` matches. Open: the age rating answers and screenshots. Never put the reviewer password in the repo.
2. Test deleting registry items with her real account, and finish the build 3 test on her iPhone (including still being signed in hours later).
3. Later: push notifications, the Elido font.

## Running things

- **Build:** `xcodebuild -project Intertwine.xcodeproj -scheme Intertwine -destination 'generic/platform=iOS Simulator' build`
- **Website locally:** `python3 -m http.server 4173 --directory guest-site`, then open http://localhost:4173. Opening the file directly won't work. (The browser pane's `preview_start` can't read ~/Documents; run the server from Bash and open the URL.)
- **Her iPhone:** the signing team is set and her Apple ID is in Xcode. Plug in and unlock the phone, then run it from Xcode. Builds signed by the paid team last about a year.
