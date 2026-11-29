#!/usr/bin/env bash
# Publish ServerSaku ke GitHub sebagai repository public + release v1.2.0.
# Cara pakai:
#   GITHUB_TOKEN=ghp_xxx ./publish.sh
set -euo pipefail

TOKEN="${GITHUB_TOKEN:?Set GITHUB_TOKEN dulu (Personal Access Token, scope repo)}"
REPO="${REPO_NAME:-serversaku}"
API="https://api.github.com"

auth=(-H "Authorization: Bearer $TOKEN" -H "Accept: application/vnd.github+json" -H "X-GitHub-Api-Version: 2022-11-28")

LOGIN="$(curl -fsS "${auth[@]}" "$API/user" | python3 -c 'import sys,json;print(json.load(sys.stdin)["login"])')"
echo "[gh] account: $LOGIN"

DESC="ServerSaku — Kelola VPS lewat SSH dari ponsel. Dashboard live, SFTP, AI via OpenCode, multi-server, dan widget. Flutter + Dart."
read -r -d '' BODY <<'JSON' || true
{
  "name": "serversaku",
  "description": "Kelola VPS lewat SSH dari ponsel — dashboard live, SFTP, AI via OpenCode, multi-server, widget. Flutter + Dart.",
  "homepage": "",
  "private": false,
  "has_issues": true,
  "has_projects": false,
  "has_wiki": false,
  "auto_init": false,
  "allow_squash_merge": true,
  "allow_merge_commit": false,
  "allow_rebase_merge": true,
  "delete_branch_on_merge": true
}
JSON

if curl -fsS "${auth[@]}" "$API/repos/$LOGIN/$REPO" >/dev/null 2>&1; then
  echo "[gh] repo $LOGIN/$REPO sudah ada, lanjut push"
else
  echo "[gh] membuat repo $LOGIN/$REPO ..."
  curl -fsS -X POST "${auth[@]}" "$API/user/repos" -d "$BODY" >/dev/null
fi

curl -fsS -X PATCH "${auth[@]}" "$API/repos/$LOGIN/$REPO" \
  -d '{"topics":["flutter","dart","android","ssh","vps","sysadmin","sftp","terminal","monitoring","opencode"]}' \
  -H "Accept: application/vnd.github+json" >/dev/null || true

if [ ! -d .git ]; then git init -b main; fi
git config user.name "Ngopi Dev"
git config user.email "dev@ngopi.local"
git add -A
git commit -m "feat: ServerSaku v1.2.0 — repo publik, docs, dan promo" || echo "[git] tidak ada perubahan baru"
git remote remove origin 2>/dev/null || true
git remote add origin "https://x-access-token:${TOKEN}@github.com/${LOGIN}/${REPO}.git"
git branch -M main
git push -u origin main

echo "[gh] membuat release v1.2.0 ..."
REL=$(curl -fsS -X POST "${auth[@]}" "$API/repos/$LOGIN/$REPO/releases" -d '{
  "tag_name":"v1.2.0",
  "name":"ServerSaku v1.2.0",
  "body":"APK release dan bundle Play Store ServerSaku 1.2.0. Lihat README untuk panduan instalasi.",
  "draft":false,
  "prerelease":false
}' || true)
UPLOAD_URL="$(printf '%s' "$REL" | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d.get("upload_url","").split("{")[0])' 2>/dev/null || true)"

# Asset release (path disesuaikan dengan mesin)
ASSETS=(
  "/home/kuro/Documents/ServerSaku.apk"
  "/home/kuro/Documents/ServerSaku.aab"
  "$PWD/docs/promo/serversaku-reels.mp4"
)
for f in "${ASSETS[@]}"; do
  [ -f "$f" ] || continue
  name="$(basename "$f")"
  echo "[gh] upload $name"
  curl -fsS -X POST -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/octet-stream" \
    --data-binary "@$f" "$UPLOAD_URL?name=$name" >/dev/null || echo "[gh] gagal upload $name"
done

echo "[gh] selesai: https://github.com/$LOGIN/$REPO"
