#!/usr/bin/env bash
# 박도연 공인노무사 프로필 페이지 → GitHub Pages 배포 (pdy8691-beep.github.io)
# 사용: bash work/gh-pages/deploy.sh
set -uo pipefail
cd "$(dirname "$0")" || exit 1

REPO="${REPO:-pdy8691-beep/Doyeonpark}"
URL="${SITE_URL:-https://pdy8691-beep.github.io/Doyeonpark/}"
URL_PATH="/repos/${REPO}/pages"

export GIT_AUTHOR_NAME="pdy8691-beep"
export GIT_AUTHOR_EMAIL="318950405+pdy8691-beep@users.noreply.github.com"
export GIT_COMMITTER_NAME="$GIT_AUTHOR_NAME"
export GIT_COMMITTER_EMAIL="$GIT_AUTHOR_EMAIL"

step() { printf '\n=== %s ===\n' "$1"; }

step "1. 저장소 확인/생성"
if ! gh api "repos/${REPO}" >/dev/null 2>&1; then
  echo "저장소가 없습니다. 생성 시도..."
  gh repo create "$REPO" --public \
    --description "박도연 공인노무사 공식 프로필 페이지 (산재·직업성 암 전문)" || {
      echo "!! 리포지토리 생성 실패 — GitHub App 권한이 필요합니다."; exit 2; }
else
  echo "저장소 존재: ${REPO}"
fi

step "2. git 초기화 및 커밋"
if [ ! -d .git ]; then git init -q -b main; fi
git add -A
git -c user.name="$GIT_AUTHOR_NAME" -c user.email="$GIT_AUTHOR_EMAIL" \
    commit -q -m "docs: 박도연 공인노무사 공식 프로필 페이지 배포" || echo "(변경 없음 또는 이미 커밋됨)"
git remote get-url origin >/dev/null 2>&1 || git remote add origin "https://github.com/${REPO}.git"

step "3. push"
git push -q -u origin main || { echo "!! push 실패"; exit 3; }

step "4. GitHub Pages 활성화 (main /)"
if gh api "$URL_PATH" >/dev/null 2>&1; then
  echo "Pages 이미 활성화됨 → 재빌드 요청"
  gh api -X POST "/repos/${REPO}/pages/builds" >/dev/null 2>&1 || true
else
  gh api -X POST "/repos/${REPO}/pages" \
    -f 'source[branch]=main' -f 'source[path]=/' \
    -f 'build_type=legacy' 2>&1 | head -5
fi

step "5. 배포 대기 (최대 180초)"
for i in $(seq 1 36); do
  code=$(curl -s -o /dev/null -w '%{http_code}' "$URL")
  if [ "$code" = "200" ]; then echo "라이브 확인: $URL (HTTP 200)"; break; fi
  echo "  [$i] HTTP $code — 5초 후 재확인"
  sleep 5
done

step "6. 배포 파일 확인"
for p in "" "robots.txt" "sitemap.xml" "assets/parkdoyeon-main.jpg"; do
  printf '  /%-32s %s\n' "$p" "$(curl -s -o /dev/null -w '%{http_code} %{content_type}' "$URL$p")"
done

step "7. Pages 상태"
gh api "$URL_PATH" -q '{status: .status, url: .html_url, branch: .source.branch, path: .source.path}' 2>&1 | head -10
