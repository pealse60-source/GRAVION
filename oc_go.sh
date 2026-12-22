#!/data/data/com.termux/files/usr/bin/bash
CFG="$HOME/.config/opencode/opencode.json"
LOG="$HOME/GRAVION/.oc_out.log"
cd ~/GRAVION || exit 1

for i in $(seq 1 10); do
  echo "=== Попытка $i/10 ==="
  opencode run "$1" 2>&1 | tee "$LOG"
  if grep -qE "Free usage limit|used today's free messages" "$LOG"; then
    echo ">>> Лимит на ключе, переключаю..."
    python3 - "$CFG" << 'PY'
import json, sys
p = sys.argv[1]
d = json.load(open(p, encoding='utf-8'))
for pl in d.get("plugin", []):
    if isinstance(pl, list) and pl[0] == "opencode-failover":
        k = pl[1]["providers"]["opencode"]["keys"]
        k.append(k.pop(0))
json.dump(d, open(p, "w", encoding='utf-8'), indent=2, ensure_ascii=False)
print(">>> Новый первый ключ:", k[0][:18] + "...")
PY
  else
    echo ">>> Готово."
    break
  fi
done
