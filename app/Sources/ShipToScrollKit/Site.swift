import Foundation

/// Every address the app sends the user to, in one place.
///
/// shiptoscroll.com is not wired up yet, so this points at the Vercel
/// deployment. When the domain goes live, change `origin` here (and
/// `SITE_URL` in `web/src/config.ts`) and nothing else has to move.
public enum Site {
    /// Canonical origin, no trailing slash.
    public static let origin = "https://shiptoscroll.vercel.app"

    /// Where a blocked tab is sent while the vault is empty
    /// (CLAUDE.md section 5.4).
    public static let lockPage = origin + "/locked"

    /// The pricing section, opened from the license screen.
    public static let pricing = origin + "/#pricing"
}
