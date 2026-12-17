#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"

# Release signing key, kept next to this script (gitignored)
KEYSTORE_FILE="${SCRIPT_DIR}/release-key.jks"

# nekrovpn checkout that builds the Android native libraries
# (main/build.gradle.kts, buildOpenVpnAndroid); defaults to a sibling checkout
NEKROVPN_PATH="${NEKROVPN_PATH:-${SCRIPT_DIR}/../nekrovpn}"

# Server settings
NEKRO_URL="https://nekro.efreet.ru"
NEKRO_API_TOKEN="2217940d36ad3c737f4cb62edd8bf590ee1b69a1fda25910dd5b4064cd08abef"

UPLOAD=false
for arg in "$@"; do
    case "$arg" in
        --upload) UPLOAD=true ;;
    esac
done

if [ ! -f "${KEYSTORE_FILE}" ]; then
    echo "ERROR: signing key not found: ${KEYSTORE_FILE}" >&2
    exit 1
fi

if [ ! -f "${NEKROVPN_PATH}/build.sh" ]; then
    echo "ERROR: nekrovpn checkout not found: ${NEKROVPN_PATH} (set NEKROVPN_PATH)" >&2
    exit 1
fi
NEKROVPN_PATH="$(cd "${NEKROVPN_PATH}" && pwd)"
export NEKROVPN_PATH

./gradlew assembleUiOvpn23Release \
  -PkeystoreFile="${KEYSTORE_FILE}" \
  -PkeystorePassword=android \
  -PkeystoreAliasPassword=android \
  -PkeystoreAlias=release

APK_PATH="main/build/outputs/apk/uiOvpn23/release/main-ui-ovpn23-arm64-v8a-release.apk"

echo "Done: ${APK_PATH}"

if [ "${UPLOAD}" = true ]; then
    echo "==> Uploading OpenVPN-Connect.apk to ${NEKRO_URL}"
    http_code=$(curl -s -o /tmp/upload-response.json -w "%{http_code}" \
        -X POST \
        -H "Authorization: Bearer ${NEKRO_API_TOKEN}" \
        -H "Content-Type: application/octet-stream" \
        --data-binary "@${APK_PATH}" \
        "${NEKRO_URL}/api/admin/upload/OpenVPN-Connect.apk")

    if [ "${http_code}" != "200" ]; then
        echo "ERROR: Upload failed (HTTP ${http_code})"
        cat /tmp/upload-response.json 2>/dev/null
        exit 1
    fi

    echo "==> Upload OK: $(cat /tmp/upload-response.json)"
fi
