#!/data/data/com.termux/files/usr/bin/bash
CONFIG="$HOME/.config/opencode/opencode.json"
CMD=("$@")

rotate_keys() {
  python3 - "$CONFIG" << 'PY'
import json, sys
p = sys.argv[1]
with open(p, 'r', encoding='utf-8') as f:
    d = json.load(f)
for pl in d.get("plugin", []):
    if isinstance(pl, list) and pl[0] == "opencode-failover":
        keys = pl[1]["providers"]["opencode"]["keys"]
        if len(keys) > 1:
            keys.append(keys.pop(0))
with open(p, 'w', encoding='utf-8') as f:
    json.dump(d, f, indent=2, ensure_ascii=False)
print("Key rotated:", keys[0][:18] + "...")
PY
}

for i in $(seq 1 10); do
  OUT="$(opencode run "${CMD[@]}" 2>&1)"
  echo "$OUT"
  if echo "$OUT" | grep -qE "Free usage limit reached|usage limit|429|rate limit"; then
    echo "--- Лимит! Меняю ключ ($i/10) ---" >&2
    rotate_keys
    sleep 2
  else
    exit 0
  fi
done
echo "Все ключи упёрлись в лимит." >&2
exit 1
