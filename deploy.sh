#!/usr/bin/env bash
# 채움스튜디오 비서실 대시보드 — GitHub Pages 배포 스크립트
# 전제: 저장소 jihun6598-tech/chaewoom-dashboard 가 존재해야 한다(앱 설치 권한으로는 생성 불가).
set -uo pipefail

REPO="jihun6598-tech/chaewoom-dashboard"
SITE="https://jihun6598-tech.github.io/chaewoom-dashboard/"
API="https://api.github.com"
CDIR="$(cd "$(dirname "$0")" && pwd)"
export HTTPS_PROXY="${PICKLE_FORWARD_PROXY:-}" SSL_CERT_FILE="${PICKLE_FORWARD_CA_FILE:-}"

echo "== 1) 저장소 확인: $REPO"
code=$(curl -sg -o /tmp/repo.json -w '%{http_code}' "$API/repos/$REPO")
echo "   HTTP $code"
if [ "$code" != "200" ]; then
  echo "   저장소가 없습니다. 지훈님이 github.com/new 에서 만들어야 합니다."
  exit 1
fi
python3 -c "import json;d=json.load(open('/tmp/repo.json'));print('   default_branch =',d.get('default_branch'),'| private =',d.get('private'),'| html_url =',d.get('html_url'))"

cd "$CDIR"
echo "== 2) 원격 연결 및 병합 준비"
git remote remove origin 2>/dev/null
git remote add origin "https://github.com/$REPO.git"
if git fetch -q origin main 2>/dev/null; then
  echo "   origin/main 존재 → rebase 후 푸시"
  git rebase origin/main || { echo "   rebase 실패"; exit 1; }
else
  echo "   origin/main 없음(빈 저장소 또는 첫 푸시)"
fi

echo "== 3) 푸시"
git push -u origin main 2>&1 | tail -5
echo "   push exit=$?"

echo "== 4) GitHub Pages 활성화 시도"
curl -sg -o /tmp/pages.json -w '   POST /pages HTTP %{http_code}\n' -X POST \
  -H "Content-Type: application/json" \
  -d '{"source":{"branch":"main","path":"/"}}' "$API/repos/$REPO/pages"
head -c 300 /tmp/pages.json; echo

echo "== 5) 상태 조회"
curl -sg -o /tmp/pagesget.json -w '   GET /pages HTTP %{http_code}\n' "$API/repos/$REPO/pages"
cat /tmp/pagesget.json | head -c 400; echo

echo "== 6) 사이트 응답 확인 (최대 3분)"
for i in $(seq 1 18); do
  c=$(curl -sg -o /tmp/site.html -w '%{http_code}' "$SITE")
  echo "   [$i] $SITE → HTTP $c"
  if [ "$c" = "200" ]; then
    grep -o '<title>[^<]*</title>' /tmp/site.html | head -1
    curl -sg -o /dev/null -w '   manifest.json → HTTP %{http_code}\n' "$SITE/manifest.json"
    curl -sg -o /dev/null -w '   apple-touch-icon.png → HTTP %{http_code} (%{content_type})\n' "$SITE/apple-touch-icon.png"
    exit 0
  fi
  sleep 10
done
echo "   3분 내 200 응답 없음 — Pages 설정을 지훈님이 직접 켜야 할 수 있습니다:"
echo "   https://github.com/$REPO/settings/pages"
exit 2
