#!/bin/sh
set -eu
HELPERS="$TARGET_BUILD_DIR/$CONTENTS_FOLDER_PATH/Library/Helpers"
AGENTS="$TARGET_BUILD_DIR/$CONTENTS_FOLDER_PATH/Library/LaunchAgents"
mkdir -p "$HELPERS" "$AGENTS"
ARCH="${NATIVE_ARCH_ACTUAL:-$(uname -m)}"
xcrun swiftc -module-cache-path "$DERIVED_FILE_DIR/AgentModuleCache" -swift-version 6 -sdk "$SDKROOT" -target "${ARCH}-apple-macos${MACOSX_DEPLOYMENT_TARGET}" \
    "$SRCROOT/Agent/UsageLimitsAgent.swift" "$SRCROOT/App/DataSource/CodexClient.swift" "$SRCROOT/App/DataSource/ClaudeUsageDataSource.swift" "$SRCROOT/Shared/Usage.swift" "$SRCROOT/Shared/Localization.swift" \
    "$SRCROOT/App/Repository/UsageRepository.swift" "$SRCROOT/App/UseCase/UsageUseCases.swift" \
    "$SRCROOT/App/DataSource/UsageDataSources.swift" "$SRCROOT/App/Repository/DefaultUsageRepository.swift" \
    -o "$HELPERS/UsageLimitsAgent"
cp "$SRCROOT/Agent/com.jjescudero.usagelimits.agent.plist" "$AGENTS/"
if [ "${CODE_SIGNING_ALLOWED:-NO}" = YES ] && [ -n "${EXPANDED_CODE_SIGN_IDENTITY:-}" ]; then
    /usr/bin/codesign --force --sign "$EXPANDED_CODE_SIGN_IDENTITY" --entitlements "$SRCROOT/App/App.entitlements" --timestamp=none "$HELPERS/UsageLimitsAgent"
fi
