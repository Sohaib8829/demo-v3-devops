#!/usr/bin/env bash
# Istemal: bash deploy.sh <version>

TAG="$1"                          # jo version lagana hai
STATE=".last_good_tag"            # aakhri achi version yahan likhi jati hai
[ -z "$TAG" ] && { echo "Version do"; exit 1; }

compose() { docker compose -f compose.yaml -f compose.prod.yaml "$@"; }

# aik version lagao aur healthy hone ka intezar karo
release() {
  export IMAGE_TAG="$1"
  if [ "$SKIP_PULL" != "1" ]; then compose pull app web || return 1; fi
  compose up -d --no-build --wait --wait-timeout 90
}

# kamyab: database update karo aur version yaad rakho
if release "$TAG"; then
  compose exec -T app php artisan migrate --force || { echo "Migration fail"; exit 1; }
  echo "$TAG" > "$STATE"
  echo "Deploy kamyab: $TAG"
  exit 0
fi

# fail: pichli achi version wapas lao
echo "Deploy fail: $TAG"
if [ -f "$STATE" ]; then
  PREVIOUS="$(cat "$STATE")"
  echo "Rollback: $PREVIOUS"
  if release "$PREVIOUS"; then echo "Rollback kamyab"; else echo "Rollback bhi fail"; fi
else
  echo "Koi pichli achi version nahi"
fi
exit 1