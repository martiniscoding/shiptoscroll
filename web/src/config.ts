/**
 * Site-wide configuration.
 *
 * Flip LAUNCHED to true on launch day: the navbar, hero, pricing card and
 * footer all swap from waitlist mode to download/buy mode from this one flag.
 */

/** false = pre-launch waitlist mode, true = the app is shipping. */
export const LAUNCHED = false;

/** Where the hero waitlist form POSTs the email address. */
export const WAITLIST_ENDPOINT = "[MY WAITLIST FORM ENDPOINT]";

/** Dodo Payments checkout link for the single-Mac lifetime license. */
export const BUY_URL = "[DODO CHECKOUT LINK]";

/** Checkout links for the multi-Mac licenses, used by the pricing tiers. */
export const BUY_URL_3 = "[DODO CHECKOUT LINK - 3 MACS]";
export const BUY_URL_5 = "[DODO CHECKOUT LINK - 5 MACS]";

/** Support address, used by the footer and the legal pages. */
export const CONTACT_EMAIL = "[MY EMAIL]";

/** Canonical origin, no trailing slash. */
export const SITE_URL = "https://shiptoscroll.com";

/** Default document title and description, overridable per page. */
export const DEFAULT_TITLE = "ShipToScroll: Your feed can wait. Ship first.";
export const DEFAULT_DESCRIPTION =
  "A calm Mac app for developers. Lock X, YouTube, Reddit or any app you choose until you've done real work. Ship features or solve DSA problems to fill your vault.";

/**
 * The solve bonus (+15 minutes for each newly solved LeetCode or
 * Codeforces problem) ships after the first release. While this is
 * false the copy stays put and wears a "Coming soon" badge; flip it to
 * true and every badge disappears on its own.
 */
export const SOLVE_BONUS_LIVE = false;
