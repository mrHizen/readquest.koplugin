#ReadQuestUX - A reader-focused library, reading tracker, and Reader Passport for KOReader.


ReadQuest 3.5.66 is a major redesign of the classic ReadQuest experience. It moves away from the original RPG-style loop and puts the reader's real library and reading history at the center: browse books, track reading sessions, organize a TBR queue, make reading plans, follow weekly reading challenges, and review long-term progress.

> **Current release:** 3.5.66  
> **Platform:** KOReader  
> **Interface:** ReadQuest UX, with configurable KOReader integration  
> **License:** GNU GPL v3.0 — see [`LICENSE`](LICENSE)


[![Support via PayPal](https://img.shields.io/badge/Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://www.paypal.com/paypalme/sinhsoi)
[![Latest Release](https://img.shields.io/github/v/release/mrHizen/readquest.koplugin?display_name=tag)](https://github.com/mrHizen/readquest.koplugin/releases)

---

## Highlights

- **Book Collection home:** browse the KOReader library with book covers, grid or list layout, search, sorting, filters, and book details.
- **Reader Passport:** reader ranks, reading milestones, awards, completed-book timeline, and a shareable profile card.
- **Reading history and analytics:** page and time totals, session history, active days, reading calendar, reading pace, and weekly/monthly/yearly summaries.
- **Reading plans and TBR:** keep a want-to-read queue, set a deadline for a book, and follow the progress needed to reach it.
- **Weekly reading challenges:** reader-focused goals based on pages, active reading days, books, and daily goals.
- **KOReader Statistics import:** use existing reading history from KOReader's Statistics database without writing to that database.
- **Customizable controls:** Quick Controls, navigation shortcuts, status-bar progress, notifications, and reading preferences.
- **Local backups and updater:** create or restore ReadQuest backups and check for releases from the project's GitHub repository.

## What changed from the classic v3.4.0 release?

The classic v3.4.0 release described ReadQuest as an RPG reading game. Its main loop used EXP, levels, daily-goal bonuses and streak multipliers, book Boss battles, loot drops, inventory/trophies, and RPG achievements.

ReadQuest 3.5.66 takes a different direction:

| Area | Classic v3.4.0 experience | ReadQuest 3.5.66 |
|---|---|---|
| Main focus | RPG progression layered over reading | Real reading history and library management |
| Home screen | RPG dashboard and game-oriented screens | Book Collection |
| Progression | EXP, levels, streak multipliers, Boss rewards | Reader ranks based on completed books, plus page-reading milestones |
| Book interaction | Treat a book as a Boss encounter | Browse, search, filter, edit metadata, organize, and track books |
| Rewards | Boss victories, random loot, inventory, trophies | Reader awards, milestones, weekly reading challenges, and recaps |
| Reading organization | Primarily game progress and achievements | TBR queue, custom collections, tags, series, and reading plans |
| Statistics | RPG-oriented recap and session EXP | Reading pages, time, sessions, active days, pace, and period trends |
| KOReader data | ReadQuest's own reading/game state | Can read existing KOReader Statistics history for the Reader Passport |

This is a **Reader-only release**. EXP, Boss battles, loot, inventory, and the old Gamer/RPG progression are no longer part of the active Reader Passport experience. The new reader rank is based on completed books rather than accumulated EXP. Weekly challenges are reading goals, not RPG reward loops.

### Important upgrade note

When upgrading an older Gamer/RPG installation to 3.5.66, ReadQuest migrates compatible reading data and removes legacy Gamer/RPG progression fields from **ReadQuest's own storage**. Reading totals and history, sessions, reading plans, TBR data, and Book Collection metadata are retained where they are compatible with the Reader data model.

**Legacy EXP, Boss, loot, inventory, and RPG achievement progress is not carried forward as Reader Passport progress.** Back up your ReadQuest data before upgrading if you want to keep a copy of the old installation's state.

The migration does not modify KOReader's Statistics database, per-book DocSettings, or the original book files.

---

## Features

### 1. Book Collection

Book Collection is the ReadQuest home screen and provides a library view built around the books available to KOReader.

- Browse book covers in **grid** or **list** layout.
- Search by book information and sort the library using available book fields.
- Filter by reading state, favorites, TBR, reading-again status, author, genre/tags, series, and custom collections.
- Open a book's details to review its available metadata and reading progress.
- Edit ReadQuest metadata such as title, author, tags, genre, and series without renaming the original book file.
- Mark books as favorites, add them to TBR, mark them for rereading, hide them from normal views, or add them to one or more custom collections.
- Create, rename, and delete custom collections. A collection is an organizational label; it does not move or delete the books it contains.
- Detect library changes and refresh the Book Collection index.

**Deleting a collection does not delete books.** It removes the collection and its membership links from ReadQuest. Deleting an actual book file is a separate, explicit action in the book-management interface.

ReadQuest also excludes its legacy generated sleep-card images from Book Collection views. Those old image files are left untouched; user files are not deleted by this cleanup.

### 2. Reader Passport

Reader Passport turns reading activity into a personal reading record rather than an RPG character sheet.

- Reader ranks progress with completed books.
- Page milestones recognize cumulative reading milestones.
- Reading awards record selected achievements and milestones.
- A completed-book timeline shows the books and completion dates recorded by ReadQuest. Covers are shown when a matching local book can be resolved.
- The passport overview brings together completed books, pages, time, active days, and other reading metrics.
- Export a Reader Passport card as an image when you want to share your reading profile.

The exported profile card is a manual sharing feature. **ReadQuest 3.5.66 does not provide a custom sleep-screen feature or generate profile images when the device sleeps.**

In 3.5.66, the abandoned custom sleep-screen integration is not active. If an older ReadQuest version changed KOReader's sleep-screen settings, the upgrade migration attempts to restore the previous KOReader settings without overwriting a different value you have chosen since then.

### 3. Reading history and analytics

ReadQuest records reading sessions and aggregates reading activity over time.

Depending on the available history, the analytics can include:

- Pages read and reading time.
- Session history and per-session details.
- Active reading days, daily-goal completion, and reading streaks.
- Average reading pace and reading consistency.
- A reading calendar based on daily activity.
- Weekly, monthly, and yearly summaries.
- Per-book statistics such as pages and time read, plus the most frequent reading time window when the underlying session data is sufficient.
- Period-over-period comparisons and page-activity trends.

Trend charts describe recorded reading activity (for example, pages read over time). They do not claim to measure a reader's subjective interest or enjoyment.

### 4. KOReader Statistics history

ReadQuest can use existing information from KOReader's local `statistics.sqlite3` database to build Reader Passport history. This is useful when you have already read books before installing or upgrading ReadQuest.

- The import reads the existing Statistics database; it does not write to or modify that database.
- Available history is reconciled with ReadQuest's local book information where possible.
- Unsupported or excluded formats may not contribute to Reader Passport book-completion counts.
- If a book cannot be matched confidently, ReadQuest avoids inventing a match.

The amount of history available depends on what KOReader has recorded and whether the relevant book can be identified.

### 5. Reading plans and TBR

- Add books to a **To Be Read (TBR)** queue.
- Create a reading plan for a book and set a target completion date.
- Track the current page and plan progress.
- Estimate the pages-per-day pace needed to meet a deadline when enough information is available.
- Complete or cancel a plan when your reading priorities change.

TBR and reading-plan entries are ReadQuest metadata. They do not move, rename, or copy the actual book files.

### 6. Weekly reading challenges

Reader-focused weekly challenges use reading activity already recorded by ReadQuest. Core objectives include:

- Read a target number of pages during the week.
- Read on a target number of days.
- Read multiple books during the week.
- Meet the daily reading goal on multiple days.

Weekly progress and recap screens help you review the week. The Reader-only challenge system does not use Boss battles, loot, or EXP rewards.

### 7. ReadQuest UX and customization

- A custom, monochrome interface designed for e-ink readability.
- Configurable ReadQuest UX integration with KOReader.
- Quick Controls for supported KOReader/device actions.
- Customizable navigation shortcuts to available KOReader tools and plugins.
- Optional reading progress in the KOReader status area.
- Configurable page-turn notifications and end-of-session summaries.
- Reading preferences such as the daily page goal and page-credit timing thresholds.
- Interface language selection or automatic language detection.

Included interface languages: **English, Vietnamese, French, Japanese, Chinese, and Korean**.

The availability of hardware-related Quick Controls (for example, frontlight or warm light) depends on the device and the KOReader build.

### 8. Backups and updates

- Create local ReadQuest backups and restore a previous backup from the plugin.
- Backup restore validates the backup before applying it and creates a safety backup of the current state first.
- Use the built-in updater to check for releases from the project's GitHub repository, or install a release manually.

The updater requires network access when checking or downloading a release. Normal reading records and plugin state are stored locally in KOReader's data/settings area.

---

## Installation

1. Download the `ReadQuest-3.5.66.zip` release package.
2. Extract the archive.
3. Copy the complete `readquest.koplugin` folder into KOReader's `plugins` directory. The resulting structure should look like this:

   ```text
   koreader/
   └── plugins/
       └── readquest.koplugin/
           ├── _meta.lua
           ├── main.lua
           ├── readquest_core.lua
           ├── readquest_i18n.lua
           ├── readquest_icons.lua
           ├── readquest_ui.lua
           ├── readquest_updater.lua
           └── icon_pack_LICENSES.txt
   ```

4. Restart KOReader.
5. Open ReadQuest from KOReader's plugin/tools menu. You can also configure ReadQuest to open at startup.

The location of the `plugins` directory depends on the KOReader installation and device. Do not place the plugin folder inside another nested `readquest.koplugin` folder.

## Updating from an earlier version

1. Back up your ReadQuest data from the plugin's backup tools, or make a copy of KOReader's settings/data directory.
2. Close KOReader.
3. Replace the old `readquest.koplugin` directory with the one from the new release. Do not delete the KOReader settings/data directory.
4. Start KOReader and allow the migration to complete.

For upgrades from the old Gamer/RPG experience, read the **Important upgrade note** above: legacy RPG progression is intentionally removed from ReadQuest storage, while compatible reading records and library metadata are retained.

## Data storage and privacy

- ReadQuest stores its own configuration, reading records, plans, TBR entries, Book Collection metadata, and backups locally in KOReader's data/settings area.
- Book Collection indexes local library files and reads book metadata/covers as needed. It does not move or copy your books just to organize them.
- KOReader Statistics history is read from the local `statistics.sqlite3` database; ReadQuest does not write to that database.
- Deleting a custom collection removes only the collection and its membership records. It does not delete the underlying books.
- The built-in updater contacts GitHub when you check for or download an update.
- ReadQuest does not require a ReadQuest account or a ReadQuest-hosted cloud service for its reading features.

## Troubleshooting

- **ReadQuest does not appear in KOReader:** check that the folder is named `readquest.koplugin`, is directly inside KOReader's `plugins` directory, and contains `_meta.lua` and the Lua source files. Restart KOReader after installation.
- **A book is missing from Book Collection:** confirm that KOReader can open the file and that the file is in a location indexed by the current KOReader library. Then use the Book Collection refresh action.
- **Historical statistics are incomplete:** confirm that KOReader has recorded the reading sessions in its Statistics database. ReadQuest cannot reconstruct history that KOReader did not store or reliably match.
- **A cover or metadata field is missing:** some formats or files do not expose complete metadata. You can edit ReadQuest's own book metadata where the interface provides that option.
- **An update fails:** install the release manually and check that the plugin folder was fully replaced rather than nested inside the previous folder.

When reporting a problem, include the KOReader version, device/firmware, ReadQuest version, steps to reproduce, and relevant KOReader log messages. Remove personal book titles or file paths from logs before sharing them publicly if you do not want to disclose them.

## Project files

- [`LICENSE`](LICENSE) — project license.
- [`icon_pack_LICENSES.txt`](icon_pack_LICENSES.txt) — notices for bundled icon assets.

## Credits

ReadQuest is built for [KOReader](https://koreader.rocks/). Thanks to the KOReader project and the open-source contributors whose work makes this plugin possible.

---

**ReadQuest 3.5.66 — a reading companion focused on your library, your reading history, and your next book.**



------------------------------
V3.4.0 ReadQuest RGP Game Rank
[Latest Release V3.4.0](https://github.com/mrHizen/readquest.koplugin/releases#release-v3.4.0)
<p align="center">
<img width="1264" height="848" alt="Gemini_Generated_Image_66qko966qko966qk" src="https://github.com/user-attachments/assets/a8e73474-c5a1-44ae-88cd-6ed590041ca3" />

</p>
---

## Screenshots

<table>
  <tr>
    <td align="center"><img src="https://github.com/user-attachments/assets/278b3b9c-8552-40d6-8425-4ca452757428" alt="ReadQuest Popup" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/21ec5261-2816-465e-ada1-85fc00c08876" alt="ReadQuest Popup" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/6c55cff7-9d59-425f-b1c3-8f1d698a48cf" alt="KOReader Reader" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/55909bd5-564d-4c3a-8a62-7408e14f07ba" alt="ReadQuest Popup" width="240" /></td>
  </tr>
  <tr>
    <td align="center"><img src="https://github.com/user-attachments/assets/fd924c55-dce0-491f-934e-e223bac59b28" alt="ReadQuest Dashboard" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/458c48b2-8646-4184-9ae0-195d7c68b930" alt="ReadQuest Screen" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/d5b61f4e-9e0d-48c6-af99-1b3af93bf4fd" alt="ReadQuest Screen" width="240" /></td>
  </tr>
  <tr>
    <td align="center"><img src="https://github.com/user-attachments/assets/364f6066-612f-43b9-be39-9b397c3b4167" alt="ReadQuest Screen" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/23f865a6-214a-43e1-9ac1-573e6be3b368" alt="ReadQuest Screen" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/ba0c8176-fddb-4b5c-8da5-c342dcfdf9d2" alt="ReadQuest Screen" width="240" /></td>
  </tr>
  <tr>
    <td align="center"><img src="https://github.com/user-attachments/assets/7b453bf3-cde9-460e-84db-6fd933960f70" alt="ReadQuest Screen" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/7e072533-5db0-4f72-8ff2-92a450acef3f" alt="ReadQuest Screen" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/73e61075-9424-4b23-92ac-3b66646841eb" alt="ReadQuest Screen" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/fd4d7845-eef4-4033-9794-318c15b1fe06" alt="ReadQuest Screen" width="240" /></td>
    <td></td>
  </tr>
</table>
## Features

### EXP, Levels & Culturally Localized Ranks

- Earn **10 base EXP for each credited page** you read.
- ReadQuest uses page-turn timing checks to discourage skimming and accidental EXP farming. A page is credited only after the configured minimum reading time and a small forward page movement; rapid turns, large page jumps and long idle intervals are not credited.
- Build EXP to level up. The EXP requirement increases with each level.
- Unlock eight ranks at levels **1, 5, 10, 15, 25, 35, 45 and 55**.
- Rank names are localized to the selected language and cultural context. For example, English uses *Novice → Apprentice → Scholar → Scribe → Master → Sage → Archmage → Grandmaster*, while Vietnamese uses titles inspired by the traditional Confucian examination system.

### Daily Quests, Goals & Reading Streaks

- Set a daily reading goal. The default is **20 credited pages per day**; the setting can be adjusted from 5 to 300 pages.
- Complete the goal to receive bonus EXP and extend your consecutive-day streak.
- Earn a **+5% page-EXP bonus per streak day**, up to a maximum of **+50%**.
- Track today's progress, pages remaining and your current streak from the main character dashboard.

### Book Bosses & Reading Progress

- Every book becomes its own Boss, with its remaining pages represented as the Boss's remaining HP.
- The Boss screen shows the current book, remaining HP, credited pages and the minimum number of valid pages required for victory.
- Defeat a Boss by reaching at least **97%** of the book or marking the book as finished, provided that you have credited the minimum required pages. Skipping directly to the end is not enough.
- A victory grants **200 EXP plus 5 EXP for every credited page** in that book, along with a random loot drop.
- Each Boss has its own battle state, so you can leave a book and return to its encounter later.

### Loot, Inventory & Trophies

- Collect randomly generated items in four rarity tiers: **Common, Rare, Epic and Legendary**.
- Reading more of a book before defeating its Boss improves the chance of receiving higher-rarity loot.
- Browse your collection in three sections:
  - **Loot:** collected items, rarity and the book each item came from.
  - **Defeated:** books whose Bosses you have defeated, including victory dates and credited pages.
  - **In Progress:** books with active Boss encounters.
- Item names and rarity labels are localized.

### 15 Achievements

Unlock achievements for reading milestones and RPG progress, including:

- Your first credited page, and lifetime milestones at **100, 1,000 and 5,000 pages**.
- Defeating **1, 5 and 20** Book Bosses.
- Maintaining **3-, 7- and 30-day** reading-goal streaks.
- Reaching **Level 10** and **Level 25**.
- Reading 30 credited pages during the **00:00–05:00** night window or the **05:00–07:00** early-morning window.
- Finding a **Legendary** loot item.

Achievement progress and unlock dates are shown in the Achievements screen. New levels, achievements, daily quests and Boss victories can trigger in-app celebration popups.

### Monthly & Yearly Reading Recaps

Review your reading activity using separate **This Month** and **This Year** views.

Each recap includes:

- Total credited pages, total reading time and EXP earned during the selected period.
- Your most active reading hour, displayed as a one-hour time window.
- The number of Bosses defeated and achievements unlocked during that period.
- A multi-book list, ordered by credited pages, with each book's title, pages read, reading time, EXP earned, most active reading hour and Boss status.
- Pagination for the book list, so the recap remains usable on smaller e-ink screens.

Use **Capture Recap Card** to take a screenshot of the recap. Older save data that does not contain per-book period statistics is handled without inventing missing reading-time or time-of-day information.

### Session Summaries & Reading Notifications

- Show a **session summary** when you close a book after credited reading. It reports reading time, credited pages, EXP gained and your current level progress.
- A session summary can also appear when KOReader resumes after a long sleep interval, if the previous session contains credited reading.
- Optional compact **+EXP** notifications appear near the bottom-right corner after credited page turns.
- Toast duration is configurable from **1 to 5 seconds** to help reduce e-ink ghosting.
- Achievement, Daily Quest, level-up and Boss-victory popups include a screenshot button.

### KOReader Status Bar & Gestures

- Optionally append your ReadQuest level, current rank and EXP progress to the KOReader ReaderFooter/status bar where the installed interface supports the integration.
- ReadQuest also broadcasts rank/latest-achievement icon data and exposes status helper functions for compatible front ends; actual icon rendering depends on the front end.
- ReadQuest registers dispatcher actions for opening the character dashboard and the current Book Boss. You can assign these actions to KOReader gestures through **Settings → Gestures**.
- Within ReadQuest screens, two-finger swipe, two-finger pan, two-finger tap and multi-swipe gestures are routed to KOReader's screenshot handler. Gesture availability can depend on the device and KOReader input configuration.

### E-Ink Friendly Interface & Customization

- Compact, monochrome interface and custom-drawn icons designed to remain readable on e-ink displays.
- Main dashboard with character level, rank, EXP progress, daily quest, streak, lifetime reading statistics and navigation to the plugin screens.
- Adjustable language, daily goal, minimum reading time per page, status-bar display, EXP toast notifications and session summaries.
- A reset option is available in Settings. It resets character progress while keeping your configuration preferences.

### Built-in GitHub Release Updater

- Check for a newer ReadQuest release directly from **Settings → Check for Updates**.
- The updater checks the latest published GitHub Release and compares its version with the installed plugin.
- Supports version tags such as `v2.5.3` and can resolve older non-versioned tags from the plugin source metadata.
- Downloads the release ZIP, checks that the required plugin files are present, validates Lua syntax and verifies that the packaged version is actually newer before installation.
- Stages the update before replacing the installed plugin and keeps a backup for rollback if the directory replacement fails.
- Prompts you to restart KOReader after a successful update.

For reliable future updates, publish each new version as a GitHub Release with a version tag (`vX.Y.Z`) and attach a ready-to-install ZIP named like `readquest.koplugin-vX.Y.Z.zip`. See [Releasing a new version](#releasing-a-new-version) below.

---

## Installation

### Manual installation

1. Download the latest ready-to-install ZIP from [GitHub Releases](https://github.com/mrHizen/readquest.koplugin/releases).
2. Extract the archive. It should contain a folder named `readquest.koplugin`.
3. Copy that folder into your KOReader `plugins/` directory:

   ```text
   koreader/
   └── plugins/
       └── readquest.koplugin/
           ├── _meta.lua
           ├── main.lua
           ├── readquest_core.lua
           ├── readquest_i18n.lua
           ├── readquest_icons.lua
           ├── readquest_ui.lua
           └── readquest_updater.lua
   ```

4. Restart KOReader.
5. Open **Tools → ReadQuest** from the main menu. Depending on your KOReader layout, the plugin may appear in the Tools section of the reader or file browser menu.

If you are upgrading manually, replace the entire old `readquest.koplugin` folder with the new one. Your ReadQuest progress is stored separately in KOReader's settings directory, but backing up your KOReader settings before upgrading is still recommended.

### Opening ReadQuest with a gesture

ReadQuest registers these KOReader actions:

- **ReadQuest: Open Character Sheet** — opens the main dashboard.
- **ReadQuest: Current Book Boss** — opens the current book's Boss screen.

Assign either action to a gesture in **KOReader Settings → Gestures**.

---

## How to Play

1. Open a book and read normally. Stay on a page for at least the configured minimum time before turning it.
2. ReadQuest credits valid forward page turns and awards EXP. Rapid flipping, large page jumps and long idle intervals do not count.
3. Complete your daily page goal to earn bonus EXP and maintain your streak.
4. Open the **Boss** screen to track the current book's remaining HP and battle progress.
5. Reach the end of the book after reading enough valid pages to defeat its Boss and receive EXP plus loot.
6. Check **Achievements**, **Inventory & Trophies**, **Ranks** and **Monthly & Yearly Recap** to follow your progress.

### Reading and Boss rules

- Default minimum time per page: **10 seconds**.
- The minimum can be adjusted from **3 to 60 seconds** in Settings.
- The internal inactivity limit is **10 minutes**; time beyond that limit is not credited as reading time.
- A valid forward turn must move 1–2 pages; ReadQuest credits one page for that event.
- A Boss normally becomes eligible for defeat at **97% book progress**. You must also meet the minimum credited-page requirement, which is based on book length (between 3 and 15 pages).
- Marking a book as finished can trigger the Boss victory check, but the minimum credited-page requirement still applies.

---

## Settings

| Setting | Default | Available options |
|---|---:|---|
| Language | Auto | Auto, Vietnamese, English, French, Japanese, Chinese or Korean |
| Show on Status Bar | On | On / Off |
| +EXP Toast | On | On / Off |
| Session Summary | On | On / Off |
| Toast Duration | 2 seconds | 1–5 seconds |
| Minimum Seconds per Page | 10 seconds | 3–60 seconds |
| Daily Page Goal | 20 pages | 5–300 pages, in increments of 5 |

The reset option erases ReadQuest character progress, including EXP, levels, achievements, Boss records and inventory. It does not reset the settings listed above.

---

## Languages

ReadQuest includes localized interface text, rank names, achievement descriptions, Boss names, loot names and rarity labels for:

- Vietnamese
- English
- French
- Japanese
- Chinese
- Korean

Language can be set to **Auto** to follow the language configured in KOReader, or selected manually in ReadQuest Settings.

---

## Releasing a New Version

To keep the in-app updater compatible, use the following release process whenever you publish an update:

1. Update the version in both `readquest_core.lua` and `_meta.lua`. The two values must match.

   ```lua
   -- readquest_core.lua
   Core.VERSION = "2.5.3"
   ```

   ```lua
   -- _meta.lua
   version = "2.5.3",
   ```

2. Create a GitHub Release with a matching version tag, for example `v2.5.3`.
3. Use a release title such as `ReadQuest v2.5.3`.
4. Attach a ready-to-install ZIP named `readquest.koplugin-v2.5.3.zip`. The ZIP must contain the `readquest.koplugin/` folder at its root and all seven required plugin files.
5. Publish it as a normal stable release (not a draft or pre-release).

Use semantic versioning consistently:

- `v2.5.3` — patch release / bug fixes.
- `v2.6.0` — minor release / new features.
- `v3.0.0` — major release / significant changes.

Do not reuse or overwrite an already published version tag. Publish a new version whenever the code changes so devices can detect the update correctly.

---

## Data & Compatibility Notes

- ReadQuest stores progress locally in KOReader's settings directory. It does not require a ReadQuest account or cloud service.
- The updater requires network access to GitHub and a published stable Release. If the device is offline, connect to Wi-Fi and check again.
- The updater validates the package before installation, but it is still good practice to back up your KOReader settings before a major update.
- Historical monthly/yearly per-book time-slot details are available only for activity recorded by versions that store those details. Older saves remain readable, but ReadQuest does not fabricate missing historical data.
- Status-bar integration and gesture behavior may vary with KOReader version, device firmware and custom UI/front-end modifications.

---

## Support & Issues

- **Bug reports / feature requests:** [GitHub Issues](https://github.com/mrHizen/readquest.koplugin/issues)
- **Releases:** [GitHub Releases](https://github.com/mrHizen/readquest.koplugin/releases)
- **Support the project:** [PayPal](https://www.paypal.com/paypalme/sinhsoi)

ReadQuest is a community plugin for KOReader. Please include your KOReader version, device model and relevant error log when reporting a problem.
