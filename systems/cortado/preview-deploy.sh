set -euo pipefail

repo=luuma-hq/platform
export GH_TOKEN
GH_TOKEN=$(<"$CREDENTIALS_DIRECTORY/github-token")
export GH_PROMPT_DISABLED=1
release=$(gh run list -R "$repo" --workflow preview.yml --branch main --event push \
  --status success --limit 1 --json databaseId,attempt --jq '.[0] | select(.) | "\(.databaseId)-\(.attempt)"')
[[ -n "$release" ]] || exit 0
[[ "$release" =~ ^[0-9]+-[0-9]+$ ]] || exit 1

cd "$STATE_DIRECTORY"
target="releases/$release"
previous=$(readlink healthy || true)
if [[ "$previous" == "$target" && "$(readlink current || true)" == "$target" ]]; then exit 0; fi
mkdir -p releases
stage=$(mktemp -d .staging.XXXXXXXX)
trap 'rm -rf -- "$stage"' EXIT

link_release() {
  ln -s "$1" "$stage/link"
  mv -Tf "$stage/link" "$2"
}

if [[ ! -d "$target" ]]; then
  gh run download "${release%-*}" -R "$repo" -n platform-preview -D "$stage/artifact"
  mkdir "$stage/site"
  python3 - "$stage/artifact/release.tar.gz" "$stage/site" <<'PY'
import sys
import tarfile
with tarfile.open(sys.argv[1], "r:gz") as archive:
    archive.extractall(sys.argv[2], filter="data")
PY
  test -s "$stage/site/start.sh"
  test -s "$stage/site/migrate.sh"
  chmod -R u=rwX,g=rX,o= "$stage/site"
  mv -T "$stage/site" "$target"
fi
unset GH_TOKEN
link_release "$target" candidate
systemctl start platform-migrate.service
link_release "$target" current
if systemctl restart platform-preview.service; then
  for ((poll=0; poll<30; poll++)); do
    status=$(curl --silent --output /dev/null --write-out '%{http_code}' --max-time 2 http://127.0.0.1:3101/healthz) || status=000
    if [[ "$status" == 200 ]]; then
      link_release "$target" healthy
      for old in releases/*; do
        if [[ "$old" =~ ^releases/[0-9]+-[0-9]+$ && "$old" != "$target" && "$old" != "$previous" ]]; then
          rm -rf -- "$old"
        fi
      done
      printf 'Published platform build %s\n' "$release"
      exit 0
    fi
    sleep 1
  done
fi

if [[ -n "$previous" ]]; then
  link_release "$previous" current
  systemctl restart platform-preview.service
else
  systemctl stop platform-preview.service
  rm -f current
fi
printf 'Platform build %s failed readiness\n' "$release" >&2
exit 1
