#!/data/data/com.termux/files/usr/bin/bash
CONFIG="$HOME/.config/opencode/opencode.json"
cd ~/GRAVION || exit 1
LOG="/tmp/oc_out.log"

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
print(">>> Ключ переключён на:", keys[0][:18] + "...")
PY
}

for i in $(seq 1 10); do
  echo "=== Попытка $i/10 ($(date)) ==="
  : > "$LOG"
  opencode run "$1" 2>&1 | tee "$LOG"
  if grep -qE "Free usage limit reached|usage limit|429|rate limit" "$LOG"; then
    echo ">>> Лимит! Меняю ключ..."
    rotate_keys
    sleep 2
  else
    break
  fi
done
