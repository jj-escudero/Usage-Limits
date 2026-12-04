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

    static var claudeConnect: String {
        text("claude.connect")
    }

    static var returnToCodex: String {
        text("claude.return_codex")
    }

    static var claudeInstructions: String {
        text("claude.instructions")
    }

    static var claudeOpenTerminal: String {
        text("claude.open_terminal")
    }

    static var claudeStatusLineInstructions: String {
        text("claude.statusline.instructions")
    }

    static var claudeConfigure: String {
        text("claude.configure")
    }

    static var claudeSetupSuccess: String {
        text("claude.setup.success")
    }

    static var claudeInvalidSettings: String {
        text("claude.setup.invalid_settings")
    }

    static var claudeExistingStatusLine: String {
        text("claude.setup.existing_statusline")
    }

    static var claudeHelperUnavailable: String {
        text("claude.setup.helper_unavailable")
    }

    static var claudeCredentialsUnavailable: String {
        text("claude.credentials_unavailable")
    }

    static var claudeUnauthorized: String {
        text("claude.unauthorized")
    }

    static var claudeRateLimited: String {
        text("claude.rate_limited")
    }

    static var claudeUsageUnavailable: String {
        text("claude.usage_unavailable")
    }

    static var claudeInvalidResponse: String {
        text("claude.invalid_response")
    }

    static var claudeFieldsUnavailable: String {
        text("claude.fields_unavailable")
    }

    static var claudeFieldAbsent: String {
        text("claude.field_absent")
    }

    static var claudeFieldNull: String {
        text("claude.field_null")
    }

    static var claudeFieldPresent: String {
        text("claude.field_present")
    }

    static func claudeMissingLimits(_ fields: String) -> String {
        String(format: text("claude.missing_limits"), fields)
    }

    static func claudeHTTPStatus(_ status: Int) -> String {
        String(format: text("claude.http_status"), Int64(status))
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

    static var usageDaily: String {
        text("usage.daily")
    }

    static var usageSpend: String {
        text("usage.spend")
    }

    static var usageResetUnavailable: String {
        text("usage.reset_unavailable")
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

    static func spendOf(_ used: String, _ limit: String) -> String {
        String(format: text("usage.spend_of"), used, limit)
    }

    static func backgroundRegistrationError(_ message: String) -> String {
        String(format: text("background.registration_error"), message)
    }
}
