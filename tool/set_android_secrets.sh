#!/usr/bin/env bash
# Stores the Android release key in the GitHub repository's Actions secrets,
# for .github/workflows/build.yml:
#   ANDROID_KEYSTORE           base64 of the .jks file
#   ANDROID_KEYSTORE_PASSWORD  its password
#
# Reads the key and password from the local files made when the key was
# created; the values go to gh on stdin, never on the command line or screen.
#
# Usage: tool/set_android_secrets.sh [properties file] [repo]
#   defaults: ~/.android/rustybucket-release.properties, alt-swrm/rustybucket
# Needs: gh, logged in with access to the repository (gh auth status).

set -euo pipefail

PROPS="${1:-$HOME/.android/rustybucket-release.properties}"
REPO="${2:-alt-swrm/rustybucket}"

command -v gh >/dev/null || { echo "gh is not installed" >&2; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "gh is not logged in: run gh auth login" >&2; exit 1; }
[ -r "$PROPS" ] || { echo "can't read $PROPS" >&2; exit 1; }

prop() { sed -n "s/^$1=//p" "$PROPS" | head -1; }
store_file="$(prop storeFile)"
store_password="$(prop storePassword)"
key_password="$(prop keyPassword)"

[ -n "$store_file" ] && [ -r "$store_file" ] || { echo "keystore not found: '$store_file'" >&2; exit 1; }
[ -n "$store_password" ] || { echo "storePassword missing in $PROPS" >&2; exit 1; }
# The workflow passes one password for both the store and the key.
if [ -n "$key_password" ] && [ "$key_password" != "$store_password" ]; then
  echo "keyPassword differs from storePassword; the workflow expects them to match" >&2
  exit 1
fi

# Check the password opens the keystore and the alias the workflow uses exists.
RB_STORE_PASSWORD="$store_password" keytool -list -keystore "$store_file" \
  -storepass:env RB_STORE_PASSWORD -alias rustybucket >/dev/null 2>&1 \
  || { echo "the password doesn't open $store_file, or alias 'rustybucket' is missing" >&2; exit 1; }

echo "Setting secrets on $REPO from $store_file"
base64 -w0 "$store_file" | gh secret set ANDROID_KEYSTORE --repo "$REPO"
printf '%s' "$store_password" | gh secret set ANDROID_KEYSTORE_PASSWORD --repo "$REPO"

gh secret list --repo "$REPO" | grep -E '^ANDROID_KEYSTORE(_PASSWORD)?\b'
