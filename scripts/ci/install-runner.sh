#!/usr/bin/env bash
# Registers this Mac as the not-now-mac GitHub Actions runner and starts it
# as a launchd user service. Safe to run again.
set -euo pipefail
[[ $(uname -s) == Darwin && $(uname -m) == arm64 ]] || { echo 'Requires an Apple Silicon Mac.' >&2; exit 1; }
runner_dir="$HOME/.local/share/github-actions/not-now"
export PATH="/opt/homebrew/bin:$PATH"
xcodebuild -version
gh auth status
# The repository is public. Require approval before any outside contributor's
# workflow runs, so a fork cannot reach this Mac unreviewed.
gh api --method PUT repos/lucasscariot/not-now/actions/permissions/fork-pr-contributor-approval \
  -f approval_policy=all_external_contributors
mkdir -p "$runner_dir"
chmod 700 "$runner_dir"
cd "$runner_dir"
if [[ ! -f .runner ]]; then
  version=2.338.2
  archive="actions-runner-osx-arm64-$version.tar.gz"
  curl --fail --location --retry 3 --output "$archive" "https://github.com/actions/runner/releases/download/v$version/$archive"
  echo "25a065af409ffa317ab4d5a3b614dd15fc9c40f2172bc1b35a1b1258e919a388  $archive" | shasum -a 256 -c -
  tar xzf "$archive"
  rm "$archive"
  export ACTIONS_RUNNER_INPUT_TOKEN
  ACTIONS_RUNNER_INPUT_TOKEN=$(gh api --method POST repos/lucasscariot/not-now/actions/runners/registration-token --jq .token)
  ./config.sh --unattended --url https://github.com/lucasscariot/not-now \
    --name not-now-mac --labels not-now-mac --work _work
  unset ACTIONS_RUNNER_INPUT_TOKEN
fi
if [[ ! -f .service ]]; then
  ./svc.sh install
fi
# GitHub's service starts in a security session of its own, where the login
# keychain is locked and codesign fails with errSecInternalComponent. Xcode signs
# with the identities in that keychain, so run in the user's session instead.
plist="$HOME/Library/LaunchAgents/actions.runner.lucasscariot-not-now.not-now-mac.plist"
if /usr/libexec/PlistBuddy -c 'Print :SessionCreate' "$plist" >/dev/null 2>&1; then
  ./svc.sh stop || true
  /usr/libexec/PlistBuddy -c 'Delete :SessionCreate' "$plist"
fi
./svc.sh start
./svc.sh status
