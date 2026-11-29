#!/usr/bin/env bash
set -euo pipefail

# Build and package PulseTask (Apple Silicon arm64) into .dmg, .zip, and SHA256SUMS.txt.
# Usage:
#   ./scripts/build-release.sh [VERSION] [BUILD_NUMBER]
# Example:
#   ./scripts/build-release.sh 0.2.0 10

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${1:-0.2.0}"
BUILD_NUMBER="${2:-1}"
OUT_DIR="${OUT_DIR:-${ROOT_DIR}/dist}"
DERIVED_DATA="${DERIVED_DATA:-${ROOT_DIR}/build/DerivedData}"
SIGN_IDENTITY="${CODE_SIGN_IDENTITY:--}"
TEAM_ID="${APPLE_TEAM_ID:-}"
if [[ -z "${TEAM_ID}" && "${SIGN_IDENTITY}" =~ \(([A-Z0-9]{10})\)$ ]]; then
  TEAM_ID="${BASH_REMATCH[1]}"
fi

APP_NAME="PulseTask"
APP_BUNDLE="${DERIVED_DATA}/Build/Products/Release/${APP_NAME}.app"
DMG_NAME="${APP_NAME}-${VERSION}-arm64.dmg"
ZIP_NAME="${APP_NAME}-${VERSION}-arm64.zip"

echo "==> Building ${APP_NAME} v${VERSION} (${BUILD_NUMBER}) for arm64 (Release)..."
mkdir -p "${OUT_DIR}"

XCODEBUILD_ARGS=(
  -project "${ROOT_DIR}/PulseTask.xcodeproj"
  -scheme "${APP_NAME}"
  -configuration Release
  -destination "platform=macOS,arch=arm64"
  -derivedDataPath "${DERIVED_DATA}"
  ARCHS=arm64
  ONLY_ACTIVE_ARCH=NO
  MARKETING_VERSION="${VERSION}"
  CURRENT_PROJECT_VERSION="${BUILD_NUMBER}"
  CODE_SIGN_IDENTITY="${SIGN_IDENTITY}"
)

if [[ "${SIGN_IDENTITY}" == "-" ]]; then
  XCODEBUILD_ARGS+=(
    CODE_SIGNING_REQUIRED=NO
    CODE_SIGNING_ALLOWED=YES
  )
else
  XCODEBUILD_ARGS+=(
    CODE_SIGN_STYLE=Manual
    CODE_SIGNING_REQUIRED=YES
    CODE_SIGNING_ALLOWED=YES
    CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO
    ENABLE_HARDENED_RUNTIME=YES
    OTHER_CODE_SIGN_FLAGS="--timestamp"
  )
  if [[ -n "${TEAM_ID}" ]]; then
    XCODEBUILD_ARGS+=(DEVELOPMENT_TEAM="${TEAM_ID}")
  fi
fi

xcodebuild "${XCODEBUILD_ARGS[@]}" clean build

if [[ ! -d "${APP_BUNDLE}" ]]; then
  echo "ERROR: Expected app bundle not found at ${APP_BUNDLE}" >&2
  exit 1
fi

echo "==> Verifying code signature on ${APP_NAME}.app..."
codesign --verify --deep --strict --verbose=2 "${APP_BUNDLE}"

if [[ "${SIGN_IDENTITY}" != "-" ]]; then
  echo "==> Verifying Release entitlements (must not include get-task-allow)..."
  for TARGET_BIN in "${APP_BUNDLE}" "${APP_BUNDLE}/Contents/PlugIns/PulseTaskWidgets.appex"; do
    if [[ -d "${TARGET_BIN}" ]]; then
      ENTITLEMENTS_OUT="$(codesign -d --entitlements - --xml "${TARGET_BIN}" 2>/dev/null || true)"
      if echo "${ENTITLEMENTS_OUT}" | grep -q "com.apple.security.get-task-allow"; then
        echo "ERROR: ${TARGET_BIN} contains com.apple.security.get-task-allow, which Apple notarization rejects." >&2
        exit 1
      fi
    fi
  done
fi

rm -f "${OUT_DIR}/${ZIP_NAME}" "${OUT_DIR}/${DMG_NAME}" "${OUT_DIR}/SHA256SUMS.txt"

echo "==> Packaging ${DMG_NAME}..."
STAGING_DIR="$(mktemp -d)"
trap 'rm -rf "${STAGING_DIR}"' EXIT
cp -R "${APP_BUNDLE}" "${STAGING_DIR}/${APP_NAME}.app"
ln -s /Applications "${STAGING_DIR}/Applications"

hdiutil create \
  -volname "${APP_NAME} ${VERSION}" \
  -srcfolder "${STAGING_DIR}" \
  -ov \
  -format UDZO \
  "${OUT_DIR}/${DMG_NAME}"

if [[ "${SIGN_IDENTITY}" != "-" ]]; then
  echo "==> Signing ${DMG_NAME}..."
  codesign --force --sign "${SIGN_IDENTITY}" --timestamp "${OUT_DIR}/${DMG_NAME}"
  codesign --verify --verbose=2 "${OUT_DIR}/${DMG_NAME}"
fi

# Optional Apple Notarization if credentials are provided in environment.
# Notarizing the DMG also notarizes the embedded PulseTask.app and PulseTaskWidgets.appex,
# allowing us to staple both the DMG and the .app bundle before creating the ZIP archive.
NOTARIZED=false
NOTARY_AUTH_ARGS=()
if [[ "${SIGN_IDENTITY}" != "-" ]]; then
  if [[ -n "${NOTARY_KEYCHAIN_PROFILE:-}" ]]; then
    NOTARY_AUTH_ARGS=(--keychain-profile "${NOTARY_KEYCHAIN_PROFILE}")
  elif [[ -n "${APPLE_ID:-}" && -n "${APPLE_APP_SPECIFIC_PASSWORD:-}" && -n "${TEAM_ID}" ]]; then
    NOTARY_AUTH_ARGS=(--apple-id "${APPLE_ID}" --password "${APPLE_APP_SPECIFIC_PASSWORD}" --team-id "${TEAM_ID}")
  fi
fi

if [[ ${#NOTARY_AUTH_ARGS[@]} -gt 0 ]]; then
  echo "==> Submitting ${DMG_NAME} for Apple notarization..."
  NOTARY_JSON="$(xcrun notarytool submit "${OUT_DIR}/${DMG_NAME}" "${NOTARY_AUTH_ARGS[@]}" --wait --output-format json)"
  echo "${NOTARY_JSON}"

  NOTARY_STATUS="$(python3 -c 'import json, sys; print(json.load(sys.stdin).get("status", ""))' <<< "${NOTARY_JSON}")"
  NOTARY_ID="$(python3 -c 'import json, sys; print(json.load(sys.stdin).get("id", ""))' <<< "${NOTARY_JSON}")"

  if [[ "${NOTARY_STATUS}" != "Accepted" ]]; then
    echo "ERROR: Apple notarization failed with status '${NOTARY_STATUS}' (submission id: ${NOTARY_ID})." >&2
    if [[ -n "${NOTARY_ID}" ]]; then
      echo "==> Fetching notarization log for ${NOTARY_ID}..." >&2
      xcrun notarytool log "${NOTARY_ID}" "${NOTARY_AUTH_ARGS[@]}" >&2 || true
    fi
    exit 1
  fi
  NOTARIZED=true
fi

staple_with_retry() {
  local target="$1"
  local attempt
  for attempt in 1 2 3 4 5; do
    if xcrun stapler staple "${target}"; then
      xcrun stapler validate "${target}"
      return 0
    fi
    echo "Stapler attempt ${attempt}/5 failed for ${target}; retrying in 10s..." >&2
    sleep 10
  done
  echo "ERROR: Failed to staple notarization ticket to ${target} after 5 attempts." >&2
  return 1
}

if [[ "${NOTARIZED}" == "true" ]]; then
  echo "==> Stapling notarization tickets to ${DMG_NAME} and ${APP_NAME}.app..."
  staple_with_retry "${OUT_DIR}/${DMG_NAME}"
  staple_with_retry "${APP_BUNDLE}"
fi

echo "==> Packaging ${ZIP_NAME}..."
ditto -c -k --sequesterRsrc --keepParent "${APP_BUNDLE}" "${OUT_DIR}/${ZIP_NAME}"

echo "==> Generating SHA256SUMS.txt..."
(
  cd "${OUT_DIR}"
  shasum -a 256 "${DMG_NAME}" "${ZIP_NAME}" > SHA256SUMS.txt
)

echo "==> Release artifacts ready in ${OUT_DIR}:"
ls -lh "${OUT_DIR}/${DMG_NAME}" "${OUT_DIR}/${ZIP_NAME}" "${OUT_DIR}/SHA256SUMS.txt"
cat "${OUT_DIR}/SHA256SUMS.txt"
