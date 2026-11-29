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
    ENABLE_HARDENED_RUNTIME=YES
    OTHER_CODE_SIGN_FLAGS="--timestamp"
  )
fi

xcodebuild "${XCODEBUILD_ARGS[@]}" clean build

if [[ ! -d "${APP_BUNDLE}" ]]; then
  echo "ERROR: Expected app bundle not found at ${APP_BUNDLE}" >&2
  exit 1
fi

echo "==> Packaging ${ZIP_NAME}..."
rm -f "${OUT_DIR}/${ZIP_NAME}" "${OUT_DIR}/${DMG_NAME}" "${OUT_DIR}/SHA256SUMS.txt"
ditto -c -k --sequesterRsrc --keepParent "${APP_BUNDLE}" "${OUT_DIR}/${ZIP_NAME}"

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
fi

# Optional Apple Notarization if credentials are provided in environment
if [[ -n "${APPLE_ID:-}" && -n "${APPLE_APP_SPECIFIC_PASSWORD:-}" && -n "${APPLE_TEAM_ID:-}" && "${SIGN_IDENTITY}" != "-" ]]; then
  echo "==> Submitting ${DMG_NAME} for Apple notarization..."
  xcrun notarytool submit "${OUT_DIR}/${DMG_NAME}" \
    --apple-id "${APPLE_ID}" \
    --password "${APPLE_APP_SPECIFIC_PASSWORD}" \
    --team-id "${APPLE_TEAM_ID}" \
    --wait
  xcrun stapler staple "${OUT_DIR}/${DMG_NAME}"
fi

echo "==> Generating SHA256SUMS.txt..."
(
  cd "${OUT_DIR}"
  shasum -a 256 "${DMG_NAME}" "${ZIP_NAME}" > SHA256SUMS.txt
)

echo "==> Release artifacts ready in ${OUT_DIR}:"
ls -lh "${OUT_DIR}/${DMG_NAME}" "${OUT_DIR}/${ZIP_NAME}" "${OUT_DIR}/SHA256SUMS.txt"
cat "${OUT_DIR}/SHA256SUMS.txt"
