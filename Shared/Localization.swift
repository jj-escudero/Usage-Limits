import Foundation

/// User-facing copy lives in Localizable.strings; these keys are shared by app and widget.
enum L10n {
    static var widgetConfigure: String {
        text("widget.configure")
    }

    static var widgetConfigureInstructions: String {
        text("widget.configure.instructions")
    }

    static var claudeNoData: String {
        text("claude.no_data")
    }

    static var appName: String {
        text("app.name")
    }

    static var menuName: String {
        text("menu.name")
    }

    static var menuOpen: String {
        text("menu.open")
    }

    static var menuRefresh: String {
        text("menu.refresh")
    }

    static var menuBackgroundEnable: String {
        text("menu.background.enable")
    }

    static var menuQuit: String {
        text("menu.quit")
    }

    static var usageTitle: String {
        text("usage.title")
    }

    static var usageExample: String {
        text("usage.example")
    }

    static var usageFiveHours: String {
        text("usage.five_hours")
    }

    static var usageWeekly: String {
        text("usage.weekly")
    }

    static var usageRefresh: String {
        text("usage.refresh")
    }

    static var usageUnavailable: String {
        text("usage.unavailable")
    }

    static var usageNoData: String {
        text("usage.no_data")
    }

    static var usageOpenToLogin: String {
        text("usage.open_to_login")
    }

    static var sessionConnect: String {
        text("session.connect")
    }

    static var sessionConnecting: String {
        text("session.connecting")
    }

    static var sessionChecking: String {
        text("session.checking")
    }

    static var sessionInstructions: String {
        text("session.instructions")
    }

    static var backgroundRefreshing: String {
        text("background.refreshing")
    }

    static var backgroundAllow: String {
        text("background.allow")
    }

    static var backgroundInstructions: String {
        text("background.instructions")
    }

    static var backgroundNotFound: String {
        text("background.not_found")
    }

    static var sharedSaveError: String {
        text("error.shared_save")
    }

    static var codexNotFound: String {
        text("error.codex_not_found")
    }

    static var codexNoResponse: String {
        text("error.codex_no_response")
    }

    static var codexLoginError: String {
        text("error.codex_login")
    }

    static var codexGenericError: String {
        text("error.codex_generic")
    }

    private static func text(_ key: String) -> String {
        NSLocalizedString(key, comment: "")
    }

    static func lastUpdated(_ time: String) -> String {
        String(format: text("usage.last_updated"), time)
    }

    static func nextReset(_ date: String) -> String {
        String(format: text("usage.next_reset"), date)
    }

    static func remaining(_ percent: Int) -> String {
        String(format: text("usage.remaining"), Int64(percent))
    }

    static func backgroundRegistrationError(_ message: String) -> String {
        String(format: text("background.registration_error"), message)
    }
}
