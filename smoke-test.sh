#!/usr/bin/env bash
# Load a page headlessly with the built package and check that its script ran.
# Usage: ./smoke-test.sh <store path>
set -euo pipefail

work=$(mktemp -d)
browser=
cleanup() {
  if [[ -n $browser ]]; then
    kill "$browser" 2>/dev/null || true
    wait "$browser" 2>/dev/null || true
  fi
  rm -rf "$work" 2>/dev/null || true
}
trap cleanup EXIT
echo '<p id="p"></p><script>p.textContent = "result " + 6 * 7</script>' >"$work/page.html"

unset WAYLAND_DISPLAY DISPLAY XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME
HOME=$work "$1/bin/ardia" --headless --dump-dom "file://$work/page.html" \
  >"$work/dom" 2>"$work/log" &
browser=$!

# Ardia keeps running after --dump-dom, unlike Chromium, so watch its output.
for ((i = 0; i < 60; i++)); do
  if grep -q 'result 42' "$work/dom"; then
    echo "smoke test passed"
    exit 0
  fi
  kill -0 "$browser" 2>/dev/null || break
  sleep 1
done

cat "$work/log" "$work/dom" >&2
echo "smoke test failed" >&2
exit 1
