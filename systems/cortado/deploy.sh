set -euo pipefail

repo=luuma-hq/notebook
export GH_TOKEN
GH_TOKEN=$(<"$CREDENTIALS_DIRECTORY/github-token")
export GH_PROMPT_DISABLED=1
release=$(gh run list -R "$repo" --workflow build.yml --branch main --event push \
  --status success --limit 1 --json databaseId,attempt --jq '.[0] | select(.) | "\(.databaseId)-\(.attempt)"')
[[ -n "$release" ]] || exit 0
[[ "$release" =~ ^[0-9]+-[0-9]+$ ]] || exit 1

cd "$STATE_DIRECTORY"
target="releases/$release"
if [[ "$(readlink current || true)" == "$target" ]]; then exit 0; fi
mkdir -p releases
stage=$(mktemp -d .staging.XXXXXXXX)
trap 'rm -rf -- "$stage"' EXIT
if [[ ! -d "$target" ]]; then
  gh run download "${release%-*}" -R "$repo" -n notebook-static-site -D "$stage/site"
  [[ -z "$(find "$stage/site" ! -type f ! -type d -print -quit)" ]]
  for page in index.html archive/index.html research/index.html notes/index.html; do
    test -s "$stage/site/$page"
  done
  chmod -R u=rwX,g=rX,o= "$stage/site"
  mv -T "$stage/site" "$target"
fi
previous=$(readlink current || true)
ln -s "$target" "$stage/current"
mv -Tf "$stage/current" current
for old in releases/*; do
  if [[ "$old" =~ ^releases/[0-9]+-[0-9]+$ && "$old" != "$target" && "$old" != "$previous" ]]; then
    rm -rf -- "$old"
  fi
done
printf 'Published %s\n' "$release"
