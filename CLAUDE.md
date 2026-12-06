# ShipToScroll: project context

This file is the source of truth for what ShipToScroll is and how it should work.
Read it fully before planning or writing code. If a request conflicts with this
file, point out the conflict and ask before proceeding.

---

## 1. What we're building

**ShipToScroll** is a macOS menu bar app for developers. It keeps distracting
websites and apps (X, YouTube, Instagram, Reddit, anything the user picks)
locked until the user has done real work. Real work fills a **vault** of
scrolling time; the vault drains only while a distraction is open. When the
vault is empty, distractions lock again.

- Tagline / hero line: **"Your feed can wait. Ship first."**
- Hero sub line: "ShipToScroll keeps X, YouTube and Instagram locked on your
  Mac. Ship a feature or solve a DSA problem to fill your vault, then scroll
  guilt-free." Public copy never says "push": a push is how we detect work,
  not what the user thinks they are doing. Say ship, code, or solve.
- Positioning: we sell *earning* guilt-free scrolling, not *blocking*. Never
  describe it as "a website blocker". The earn mechanic is the differentiator.
- Audience (v1): working developers and indie hackers on Mac, especially the
  "build in public" crowd on X. Secondary: developers practising DSA/LeetCode
  for interviews.
- Website: shiptoscroll.com. Product name is always written **ShipToScroll**.

## 2. Business facts

- Price: one-time, per Mac, no subscription. Launch prices for the first
  100 buyers, with the regular price shown struck through:
  **1 Mac $6** (was $15, **₹399**), **3 Macs $15** (was $29, **₹999**),
  **5 Macs $25** (was $45, **₹1,699**). The rupee prices are the regional
  prices, not a conversion.
- **7-day free trial**, no card needed. After the trial, the app asks for a
  license key.
- Payments, taxes and license keys: **Dodo Payments** (merchant of record).
- Requirements: **macOS 14 or later, Apple Silicon only.**
- Distribution: direct download from our site (not the Mac App Store, because
  the sandbox blocks controlling other apps' browser tabs).

---

## 3. Core concepts and rules

**Everything rests on two lists.** Each holds apps (by bundle ID) and sites
(by domain, with optional paths), mixed freely in one list:

- **Productive:** things that earn vault time. Defaults are dev-specific —
  the coding apps found on the Mac, plus the problem pages of LeetCode,
  HackerRank and Codeforces (`leetcode.com/problems/*`, not discussion feeds
  or leaderboards).
- **Distractions:** things that are blocked and drain the vault. Defaults are
  X, YouTube, Instagram and Reddit, plus the X app.

Both are fully editable. One matcher, two instances of it, no hardcoded
notion of "a coding app" anywhere in the engine. The *defaults* are what make
this a developer's app; the mechanism itself does not care.

### 3.1 The vault
A single balance of scroll time (in seconds), persisted locally.

**Fills from three sources:**
1. **Pushes:** each `git push` to a watched repo adds **+15 min**.
2. **Time:** **15 min per hour** (1 min of vault per 4 min of work) while
   something on the productive list is frontmost.
3. **Solve bonus:** each *newly* solved LeetCode or Codeforces problem adds
   **+15 min** (see 4.4). Each problem counts once, ever.

**The earning rule (deliberately simple):**
- Every **5 minutes**, ask one question: *is something on the productive
  list frontmost — either the frontmost app, or the active tab of the
  frontmost browser?* If yes, credit 1.25 min. If no, credit nothing.
- That is the whole mechanism. There is **no idle detection**, no input
  monitoring, no per-visit caps and no thinking-time grace. We accept on
  purpose that someone who leaves their editor frontmost and walks away will
  earn: the daily limit bounds how much, and we would rather credit a few
  minutes nobody earned than steal minutes from someone who was working.
- Only the **frontmost** app (or the **active tab** of the frontmost browser)
  earns. One tick has one answer, so double counting cannot happen.
- **Daily earning limit:** default **3 hours**, user-configurable
  (2h / 3h / 4h / no limit). Pushes, time and solve bonuses all count toward
  it. This is the only backstop against farming, and that is deliberate.
- **Presence:** the tick credits nothing unless the Mac says someone is
  there. One boolean, flipped by system notifications: sleep/wake, screens
  off/on, screen locked/unlocked. This matters more than it looks: displays
  sleep after a few idle minutes while the Mac stays awake and timers keep
  firing, so without it, walking away with the editor frontmost would earn
  the whole daily limit. It is still not input monitoring: we only ask the
  system whether the screen is awake and unlocked.

If real usage shows the daily limit is too weak a backstop, the first thing
to add back is a plain idle check, not a web of rules.

**Drains:**
- Only while a blocked site is visible (the active tab of ANY non-minimized
  browser window, not just the frontmost one, to cover second monitors) or a
  blocked app is frontmost.
- When the vault reaches 0, everything blocked locks again immediately.

### 3.2 The day
- The day resets at a **user-chosen time**, default **4:00 AM** (late-night
  coding still counts for "today").
- Changing the reset time takes effect **from the next day** (prevents gaming
  an extra "new day").
- On reset the vault is **cleared to zero**. No carryover: one sentence the
  user can hold in their head.
- The same day boundary drives everything: vault reset, daily limit, streaks,
  daily card, dashboard "today".
- Use the Mac's local time zone (adapts when travelling).

### 3.3 Other rules
- **Welcome bonus:** 15 min in the vault on finishing onboarding.
- **Emergency passes:** 3 per month, each unlocks for 15 min without earning.
  The lamb judges you a little ("Meeeh. Fine. Just this once.").
- **Streak:** consecutive days with at least one earning event (a push, any
  earned coding time, or a solve).
- All numbers above are defaults and must be adjustable in Settings
  (minutes per push, minutes per coding hour, daily limit, day start,
  passes per month).

---

## 4. How detection works (technical)

### 4.1 Push detection (local, no GitHub login)
- The user picks code folders (or a parent folder like `~/code`; we scan it
  for git repos and list them, all pre-selected).
- Watch each repo's `.git/logs/refs/remotes/` for changes (FSEvents /
  DispatchSource). A new reflog line containing **"update by push"** = a push.
- Ignore entries that existed before the app started watching.
- Only pushes containing real changes count (ignore empty commits).
- Works with private, work and any-host repos (GitHub, GitLab, Bitbucket,
  self-hosted). We never read code contents.
- Limitation (document it): only pushes made from this Mac count.

### 4.2 Earning time
- `NSWorkspace` for the frontmost app and app-switch notifications.
- A timer ticks every **5 minutes**. If the frontmost app's bundle ID, or the
  frontmost browser's active tab URL, matches the productive list, credit
  1.25 min. Nothing else is checked.
- No idle detection, so no `CGEventSource` and no input monitoring at all.
- Presence comes from notifications, not polling. `NSWorkspace.shared`'s
  notification centre gives `willSleep`/`didWake` and
  `screensDidSleep`/`screensDidWake`; `DistributedNotificationCenter` gives
  `com.apple.screenIsLocked`/`com.apple.screenIsUnlocked`. They set one
  `isUserPresent` flag the tick reads. **Verify all six on a real machine.**
- Default productive apps: detect which are installed and pre-select them
  (VS Code, Cursor, Zed, Xcode, JetBrains IDEs, Terminal, iTerm2, Warp,
  Ghostty). **Verify bundle IDs on a real machine; don't trust guesses.**
- Users can add any app ("Add app…" file picker in /Applications, or
  "Add from running apps") and remove any.
- No special permissions needed for this (no Accessibility, no screen
  recording, no keylogging).

### 4.3 Browser URL reading and blocking
- Read the active tab URL (and, for the sweep, all tabs) via **Apple Events**
  in supported browsers: **Safari, Chrome, Arc, Brave, Edge.**
- Poll about once per second for the frontmost browser.
- Domain rules match the domain and subdomains. Path rules are supported
  (e.g. `youtube.com/shorts`), which later enables "Post mode" on X.
- **When the vault is empty:** redirect any blocked tab to our lock page:
  `https://shiptoscroll.com/locked?site=<domain>`.
- **All-tabs sweep** every few seconds while locked, across all windows of
  all supported browsers (kills background tabs and picture-in-picture video).
- **Unsupported browsers** (Firefox, etc.): while the vault is empty, treat
  them as blocked apps and close them, with a clear message.
- Test private/incognito windows in each browser; if hidden from Apple Events,
  close that browser's private windows (or the browser) while locked.
- macOS will ask for **Automation permission** per browser on first use.

### 4.4 Solve bonus (LeetCode, Codeforces)
- During onboarding the user optionally enters a **LeetCode username** and/or
  **Codeforces handle**. Verify the profile exists before saving.
- Every few minutes, check for newly accepted problems:
  - Codeforces: official public API.
  - LeetCode: public profile data via its unofficial endpoint. It may change,
    so on any failure, fall back silently to time-based earning, never crash.
- Never ask for passwords. Only public profile data.
- HackerRank: time counts, no solve bonus (no public way to check).
- Ship behind a feature flag: `SOLVE_BONUS_LIVE` on the website
  (`web/src/config.ts`), the same name in the app (see scope).

### 4.5 Blocking apps
- When a blocked app launches (or is running) while the vault is empty,
  quit it politely, then force-quit if it doesn't respond. Show a small
  "Meh. Locked." notification.
- **Never allow blocking** Finder, System Settings or other system apps.
- **Warn** if the user tries to block something they earn with (their editor,
  terminal, GitHub Desktop): "Meh. If you block Terminal, how will you push?"

### 4.6 App lifecycle
- `MenuBarExtra` is the home of the app. A **Dock icon is shown by default**
  and can be turned off in Settings ("Show an icon in the Dock"), which gives
  the original menu-bar-only behaviour. A menu bar app with no Dock presence
  is easy to lose: nothing to click to bring it back, and no Cmd-Tab entry.
  Clicking the Dock icon with no window open raises one.
- Launch at login via `SMAppService`, offered during onboarding (on by default,
  user confirms).
- Quit friction: on Quit, the lamb asks "Meh. Quitting unlocks everything.
  Use an emergency pass instead?" (v1).
- "Strict mode" (helper that relaunches the app, blocking without the app
  running) is **later**, not v1. Always leave the user a way out.

---

## 5. Screens

Design screenshots are in `web/design/`. Match them closely (layout, spacing,
copy, colours). Sample data in screenshots (repo names, numbers) is
illustrative; real data comes from the user's Mac.

### 5.1 Onboarding (7 steps, one window ~760×640)
1. **Welcome:** calm lamb, "Your feed can wait. Ship first.", three steps
   (Lock your distractions / Code and push / Earn scroll time),
   "Start 7-day free trial", "No card needed.", "I have a license key".
2. **What to lock:** websites (X, YouTube, Instagram, Reddit pre-checked;
   LinkedIn, Facebook, Netflix, Twitch, Hacker News unchecked), "Add a site",
   apps to close while locked (X app pre-checked, Discord, "Choose another app…").
3. **How you earn:** code folder (default `~/code`, "Change folder"), repos
   found (pre-selected), productive apps found on the Mac (pre-selected),
   "Add app…", "Add a site…".
4. **Problem solving (skippable):** switch "Count time on problem pages"
   (adds them to the productive list),
   solve bonus (+15 min per new problem) with LeetCode username and Codeforces
   handle + Connect, HackerRank "time counts, bonus not available yet",
   privacy note, Skip button.
5. **Your rules:** each push adds (+15 min), every hour of coding adds
   (+15 min), daily limit (3 hours), day starts at (4:00 AM). Steppers and
   pickers.
6. **Permissions:** browser control (an Allow button per installed supported
   browser, shows "Allowed" when granted), notifications, open at login,
   privacy note.
7. **Ready:** celebrating lamb, "You're set up. Go ship something.",
   15:00 welcome bonus, "Try it: open x.com" (opens x.com to show the lock
   page), "Finish".
Steps 2–6 have a progress bar, "Step X of 7", Back and Continue.

### 5.2 Menu bar dropdown (~360 wide)
- **Locked state:** large serif "Locked", hint `git push`, today's pushes,
  streak, watched repos with last push time, emergency passes left + "Use a pass".
- **Unlocked state:** large serif countdown (vault time left), progress bar,
  "the timer only runs while a blocked site is open", today's earning events
  (+15 min each with time), "Lock now".
- Show where today's vault came from, e.g. "52 min (37 coding, 15 pushes)".
- Menu bar glyph: single-colour lamb silhouette as a template image, with
  the remaining time next to it when unlocked.

### 5.3 Other app UI
- **Unlock notification:** "+15 minutes earned. Pushed to invoice-app."
- **Settings window:** the two lists (productive, distractions — each with
  apps and sites), watched repos, earning rules, day rules, emergency passes,
  sound on/off,
  launch at login, license.
- **Dashboard window (v1.1):** ship ratio ("4.8× more time building than
  scrolling"), built / scrolled / streak / pushes / problems solved /
  "the lamb said meh N times", built-vs-scrolled bar chart by day, where you
  built, where you scrolled, export and delete history. Blue = building,
  amber = scrolling. Only show data we already track; never invent estimates.
- **Daily share card (1200×675):** "Shipped before I scrolled." with stats and
  shiptoscroll.com, for posting on X.

### 5.4 Lock page (on the website)
`/locked?site=x.com`: lake background, angry lamb softening to calm, "Your
feed can wait.",
"{site} is locked. Ship a feature or solve a problem to fill your vault.",
terminal card, "Use an emergency pass" link. noindex.

---

## 6. Brand and design system

- Mascot: **a lamb** with a navy face, white cloud-like wool and a blue `</>`
  badge. Four moods: **calm** (default, menu, onboarding), **unimpressed**
  (blocked attempts, passes, the app's locked menu), **celebrating** (pushes,
  solves, onboarding done), and **angry** — the website's lock page only, as
  the first face a blocked visitor sees, before the lamb softens. Assets:
  `lamb-calm.png`, `lamb-unimpressed.png`, `lamb-celebrating.png`,
  `app-icon.png`, and `lamb-angry.png` (website only; the app ships three).
- Voice: calm, slightly witty, never guilt-heavy. The one place the lamb is
  angry is the moment it shuts a tab in your face, and even there it is a few
  seconds of indignation rather than a telling-off: the lock page cycles on
  to calm and ends on celebrating. The lamb's word is **"meh"**. Use it in a
  few key moments only (lock, passes, quitting). Bad days read "Tomorrow's a
  new vault," not red warnings.
- Sound: optional tiny bleat on unlock, at most once per session for "meh",
  with a sound on/off setting (default off for "meh").
- Colours:
  - `ink` #13233F (text), `ink-soft` #24365A, `muted` #4D5E7C
  - `accent` #2C5FD0 (buttons, highlights), `accent-hover` #1E4AA8
  - `sky` #F4F8FD (backgrounds), `sky-tint` #EEF4FB, `line` #D5E1F0,
    `line-strong` #C9D7EA, `surface` #FFFFFF
  - `light-blue` #9DBBEA, `amber` #E8A33D (scrolling in charts, confetti only)
- Type: system font (SF) for UI; **Instrument Serif** only for big emotional
  moments (Locked, countdown, headings); **JetBrains Mono** only for code and
  paths. Sentence case everywhere. No emoji in UI, no gradients.
- Use native SwiftUI controls styled with these tokens; keep it feeling like
  a well-made Mac app.

---

## 7. Privacy promises (must stay true in code)

- Code never leaves the Mac. We only detect *that* a push happened.
- We know only: which app is frontmost and the current browser address,
  checked locally against the user's lists. We never watch input at all.
- Never store browsing history, log keystrokes, read the screen or record input.
- The only outside requests: license activation/checks, update checks
  (Sparkle), and the optional solve-bonus profile checks.
- Stats are stored locally (last 90 days) with export and delete options.
If a feature would break one of these, stop and ask.

---

## 8. Tech stack and architecture

- **App:** Swift + SwiftUI, macOS 14+, Apple Silicon. App Sandbox **off**,
  Hardened Runtime **on**, Apple Events entitlement,
  `NSAppleEventsUsageDescription` set. Signed + notarized for release.
- **Persistence:** local only (SwiftData or SQLite via GRDB for events and
  stats; UserDefaults for simple settings; license in Keychain).
- **Licensing:** Dodo Payments license keys. Activate once, store in Keychain,
  re-check occasionally, work offline. **Never embed the Dodo secret API key
  in the app.** Use only the endpoints meant for customer devices; if
  validation needs the secret key, we add a tiny serverless function later.
- **Trial:** 7 days from first launch, then the license screen.
- **Updates:** Sparkle. Feed `appcast.xml` lives in `web/public/`.
- **Downloads:** `.dmg` files in the public repo `shiptoscroll-releases`
  (GitHub Releases only, never source code). `shiptoscroll.com/download`
  redirects to the latest `.dmg`.
- **Website:** Astro in `web/` (already built; plain CSS, almost no JS),
  deployed on Vercel with root `web/`. Config flags in `web/src/config.ts`.
- **No backend** for v1.

Suggested app modules (keep them small, testable, and separate from UI):
`VaultEngine` (balance, earn/drain, daily reset, carryover, caps),
`PushWatcher`, `ActivityTracker` (frontmost app + idle), `BrowserMonitor`
(URL reading, redirect, sweep), `AppBlocker`, `SolveChecker`,
`LicenseManager`, `StatsStore`, `SettingsStore`, plus SwiftUI views.
`VaultEngine` must be pure logic with unit tests (time injected, not read
from the clock directly).

## 9. Repo layout

```
shiptoscroll/            (private repo)
├── CLAUDE.md
├── app/                 SwiftUI Mac app
│   ├── ShipToScroll.xcodeproj
│   ├── Xcode/           Info.plist, entitlements, Assets.xcassets
│   ├── Package.swift    the same sources, for tests and dev tools
│   └── Sources/         ShipToScrollKit (everything), ShipToScroll
│                        (the entry point), MarkSheet (dev only)
└── web/                 Astro website
    ├── design/          screenshots of the designs
    └── src/assets/      source images (lamb moods, app icon, hero)
```
The app keeps its own copy of the shared images in
`app/Sources/ShipToScrollKit/Resources/`; they must stay identical to the
ones in `web/src/assets/`.
Never commit `.dmg` files, certificates, `.env` files or keys.

---

## 10. Scope

**v1 (launch):**
push detection, coding-time earning, problem-page time earning, vault with
daily reset and daily limit, site blocking (supported browsers, all-tabs
sweep, unsupported browsers closed), app blocking, emergency passes,
onboarding (7 steps; solve-bonus fields shown behind `SOLVE_BONUS_LIVE`),
menu bar locked/unlocked, today's summary + ship ratio in the menu, settings,
notifications, launch at login, quit friction, trial + Dodo license,
Sparkle updates.

**v1.1:**
solve bonus live, full dashboard window, weekly share card, Post mode on X
(allow posting, block the timeline), daily goal mode, scheduled lock,
optional GitHub connection for multi-machine users.

**Later:**
strict mode, friction mode, morning intention, friend accountability,
team licenses, Firefox support, iPhone companion.

Don't build out-of-scope features unless asked. Suggest them instead.

---

## 11. How to work in this repo

- Plan first: show the plan and file structure, wait for approval, then build
  one piece at a time.
- After each step: explain how I can test it, then commit with a clear message.
- Ask before adding any dependency.
- I'm newer to Swift: add short comments explaining what each part does and
  why, especially for macOS APIs.
- Prefer simple, readable code over clever code.
- The core loop must always work end to end:
  blocked → earn (push / code / solve) → unlocked → vault drains → blocked again.
  For testing, allow a debug setting to shorten durations (e.g. 1 min per push).
- If something in this file seems wrong or impossible on macOS, say so and
  propose an alternative instead of silently working around it.
