#!/usr/bin/env bash
# Commit an already-updated go.mod and go.sum onto the default branch.
# The daily workflow cannot open a pull request with the default
# GITHUB_TOKEN: this repository does not allow GitHub Actions to create
# pull requests. main is not protected, so a direct push lands the update.
set -euo pipefail

default_branch="${DEFAULT_BRANCH:-main}"
leftover_branch="${LEFTOVER_BRANCH:-chore/update-go-dependencies}"
retry_sleep="${PUSH_RETRY_SLEEP:-10}"

delete_leftover() {
  if git ls-remote --exit-code --heads origin "$leftover_branch" >/dev/null 2>&1; then
    git push origin --delete "$leftover_branch" \
      || echo "Could not delete leftover branch ${leftover_branch}."
  fi
}

if git diff --quiet -- go.mod go.sum; then
  echo "Go modules are already up to date."
  delete_leftover
  exit 0
fi

cp go.mod /tmp/kilhog.go.mod
cp go.sum /tmp/kilhog.go.sum

git config --local user.name "github-actions[bot]"
git config --local user.email "41898282+github-actions[bot]@users.noreply.github.com"

attempt=1
while [ "$attempt" -le 5 ]; do
  git fetch origin "$default_branch"
  git checkout -f -B "$default_branch" "origin/${default_branch}"
  cp /tmp/kilhog.go.mod go.mod
  cp /tmp/kilhog.go.sum go.sum

  if git diff --quiet -- go.mod go.sum; then
    echo "Go modules are already up to date on ${default_branch}."
    delete_leftover
    exit 0
  fi

  git add go.mod go.sum
  git commit -m "chore: update Go dependencies"

  if git push origin "HEAD:${default_branch}"; then
    echo "Pushed dependency updates to ${default_branch}."
    delete_leftover
    exit 0
  fi

  echo "Push attempt ${attempt} did not succeed."
  if [ "$attempt" -eq 5 ]; then
    exit 1
  fi
  sleep "$retry_sleep"
  attempt=$((attempt + 1))
done
