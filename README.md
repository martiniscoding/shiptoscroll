# ShipToScroll

Monorepo. The marketing site lives in `web/`, the SwiftUI menu bar app in
`app/`.

## The Mac app

```
app/
  ShipToScroll.xcodeproj  the app target: Info.plist, entitlements, icon
  Xcode/                  what the project needs and the sources do not:
                          Info.plist, entitlements, Assets.xcassets
  Package.swift           the same sources again, for `swift test` and the
                          MarkSheet dev tool
  Sources/ShipToScrollKit every view and every piece of logic
  Sources/ShipToScroll    four lines that start the app
  Sources/MarkSheet       dev only: renders brand marks and onboarding
                          steps to PNG, never shipped
```

Both build systems compile the same files, so a new source file needs no
registering in either: the Xcode target uses a synchronised folder group,
and SwiftPM globs the directory.

```sh
cd app
make run       # build with Xcode and launch
make open      # open the project in Xcode (Previews, debugger)
make test      # unit tests through SwiftPM
make shots     # render each onboarding step to .build/step-N.png
```

`make` sets `DEVELOPER_DIR` itself because the command line still points at
the Command Line Tools. To make Xcode the default everywhere, once:

```sh
sudo xcode-select -s /Applications/Xcode.app
```

The app is ad-hoc signed, which turns the Hardened Runtime off, so builds
run on this Mac and nowhere else. Signing it properly needs an Apple
Developer Program membership and a Developer ID certificate; the entitlements
and the Hardened Runtime setting are already in place for when there is one.

```
web/
  astro.config.mjs      site URL + sitemap (filters out /locked)
  vercel.json           /download -> /#pricing
  scripts/og.html       source for the 1200x630 Open Graph image
  scripts/og.mjs        renders it with headless Chrome: npm run og
  src/config.ts         LAUNCHED flag and every placeholder
  src/styles/global.css design tokens and shared primitives
  src/layouts/          BaseLayout (head, SEO), LegalLayout
  src/components/       Navbar, Hero, WaitlistForm, Terminal, Why,
                        HowItWorks, BlockList, Pricing, Faq,
                        Footer, CtaButtons
  src/pages/            index, locked, privacy, terms, refunds, 404
```

## Run it locally

The local port is set to 3001 in `astro.config.mjs` (`server.port`), which
covers both `dev` and `preview`. Override it for a single run with
`--port`.

```sh
cd web
npm install
npm run dev      # http://localhost:3001
npm run build    # static output in web/dist
npm run preview  # serve the built site, also on 3001
```

## Before launch

Everything that needs a real value is a bracketed placeholder, so
`grep -rn "\[" web/src/config.ts web/src/pages` finds all of it.

1. **`web/src/config.ts`** — `WAITLIST_ENDPOINT`, `CONTACT_EMAIL`, and one
   checkout link per pricing tier: `BUY_URL` (1 Mac), `BUY_URL_3` and
   `BUY_URL_5`. `SITE_URL` is already `https://shiptoscroll.com`.
2. **Legal pages** — `/privacy`, `/terms` and `/refunds` have the right
   shape but every section body is a placeholder, including the
   `Last updated [DATE]` line. Nothing in them is a real legal claim.
3. **Waitlist provider** — the form posts `{ "email": "..." }` as JSON to
   `WAITLIST_ENDPOINT`. Formspree, Buttondown, ConvertKit, Loops and a
   Vercel function all accept that shape. If yours wants form-encoded
   data, change the `body` and `headers` in the submit handler in
   `src/components/WaitlistForm.astro`; nothing else needs to move.

## Switching to launch mode

Set one flag in `web/src/config.ts`:

```ts
export const LAUNCHED = true;
```

That changes, with no other edits:

| Slot    | `false` (now)                   | `true`                                |
| ------- | ------------------------------- | ------------------------------------- |
| Navbar  | Join the waitlist               | Buy for $6 (secondary) + Download     |
| Hero    | email form + waitlist note      | Download for Mac + Watch the demo     |
| Pricing | Join the waitlist on all 3 tiers | Buy for $6 / $15 / $25, one link per tier |
| Footer  | Join the waitlist               | Download for Mac                      |

`BUY_URL`, `BUY_URL_3` and `BUY_URL_5` must be set first, or the buy
buttons will point at the placeholders. `/download` redirects to `/#pricing` until you repoint it in
`vercel.json` at the GitHub Releases `.dmg`.

## Deploying to Vercel

1. Push the repo to GitHub.
2. In Vercel, **Add New -> Project**, import the repo.
3. Set **Root Directory** to `web`. Vercel detects Astro and uses
   `npm run build` with output `dist`; leave those alone.
4. Deploy.
5. **Settings -> Domains**, add `shiptoscroll.com` and `www.shiptoscroll.com`.
   Vercel will show the DNS records to add at your registrar: an `A` record
   for the apex pointing at `76.76.21.21`, and a `CNAME` for `www` pointing
   at `cname.vercel-dns.com`. Vercel issues the certificate once DNS
   resolves. Pick one as primary so the other redirects to it.

If `SITE_URL` ever changes, update it in `src/config.ts` — canonical URLs,
Open Graph tags, the sitemap and `robots.txt` all read from there, except
the `Sitemap:` line in `public/robots.txt`, which is literal.

## The Open Graph image

`web/public/og.png` is committed. To regenerate it after editing
`scripts/og.html`:

```sh
cd web && npm run og
```

It drives headless Chrome over the DevTools protocol, so it needs no npm
package. It compresses the result with sharp when Astro's copy is
installed, and ships the raw screenshot when it isn't.

## Notes

- Plain CSS with custom properties. No Tailwind, no UI framework.
- The only JavaScript is the waitlist form and the hero terminal
  animation. Both are small enough that Astro inlines them, so the built
  site loads no separate JS file.
- Fonts are self-hosted through Fontsource (latin-400 subsets only):
  Instrument Serif for headings, JetBrains Mono for code. Body text uses
  the system stack.
- The page alternates sky and white bands down its length: Why (sky),
  What you can block (white), Earn (sky), How it works (white), Vault and
  Pricing (sky), then the FAQ and waitlist close it out in white. Adding a
  section means checking the one after it still alternates.
- The hero crop shifts toward the lake below 820px. The painting is
  2.3:1, so on a phone no crop keeps the lamb without putting him
  directly under the headline.
