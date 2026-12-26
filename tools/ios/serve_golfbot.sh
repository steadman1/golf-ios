#!/usr/bin/env bash
set -euo pipefail

FOLDER="${1:-/tmp/golfbot-ci}"
COMMIT="$(tr -d '[:space:]' < Fixtures/snapshots/SOURCE)"

rm -rf "$FOLDER"
git clone --quiet https://github.com/alexslep04/GolfBot.git "$FOLDER"
git -C "$FOLDER" checkout --quiet --detach "$COMMIT"

python3 -m venv "$FOLDER/.venv"
"$FOLDER/.venv/bin/pip" install --quiet -r "$FOLDER/requirements.txt"

(
    cd "$FOLDER"
    GOLFBOT_DEBUG=1 \
    GOLFBOT_HISTORY_DB="$FOLDER/golf-ci.sqlite3" \
    "$FOLDER/.venv/bin/python" -m uvicorn server:app --host 127.0.0.1 --port 8000 \
        > "$FOLDER/server.log" 2>&1 &
    echo $! > "$FOLDER/server.pid"
)

for _ in $(seq 1 60); do
    if curl -sf http://127.0.0.1:8000/golf/health > /dev/null 2>&1; then
        echo "GolfBot ($COMMIT) ready on http://127.0.0.1:8000/golf/"
        exit 0
    fi
    sleep 0.5
done

echo "GolfBot failed to start:" >&2
cat "$FOLDER/server.log" >&2 || true
exit 1
