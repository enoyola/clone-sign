#!/bin/zsh
# Opens Clone Sign in its own Chrome window that keeps rendering when covered,
# so OBS / Teams don't freeze when you switch to another app.
cd "${0:A:h}"

# start the local page server if it isn't running
if ! lsof -iTCP:8765 -sTCP:LISTEN >/dev/null 2>&1; then
  nohup python3 -m http.server 8765 >/dev/null 2>&1 &
  sleep 1
fi

# separate Chrome profile = separate Chrome process, so the flags actually apply
open -na "Google Chrome" --args \
  --user-data-dir="$HOME/.clone-sign-chrome" \
  --no-first-run --no-default-browser-check \
  --disable-backgrounding-occluded-windows \
  --disable-renderer-backgrounding \
  --disable-background-timer-throttling \
  --app=http://localhost:8765
