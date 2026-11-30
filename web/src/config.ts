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

/** Dodo Payments checkout link for the lifetime license. */
export const BUY_URL = "[DODO CHECKOUT LINK]";

/** Support address, used by the footer and the legal pages. */
export const CONTACT_EMAIL = "[MY EMAIL]";

/** Canonical origin, no trailing slash. */
export const SITE_URL = "https://shiptoscroll.com";

/** Default document title and description, overridable per page. */
export const DEFAULT_TITLE = "ShipToScroll: Your feed can wait. Ship first.";
export const DEFAULT_DESCRIPTION =
  "A calm Mac app for developers that keeps X, YouTube and Reddit locked until you push code. Every push earns 30 minutes.";
