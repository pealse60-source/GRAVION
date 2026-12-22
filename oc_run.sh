#!/data/data/com.termux/files/usr/bin/bash
CONFIG="$HOME/.config/opencode/opencode.json"
cd ~/GRAVION || exit 1

rotate_keys() {
python3 - "$CONFIG" << 'PY'
import json, sys, time, os
p = sys.argv[1]
for _ in range(6):
    try:
        with open(p, 'r', encoding='utf-8') as f:
            d = json.load(f)
        for pl in d.get("plugin", []):
            if isinstance(pl, list) and pl[0] == "opencode-failover":
                keys = pl[1]["providers"]["opencode"]["keys"]
                if len(keys) > 1:
                    keys.append(keys.pop(0))
                    print(">>> Ключ переключён на:", keys[0][:18] + "...")
        tmp = p + ".tmp"
        with open(tmp, 'w', encoding='utf-8') as f:
            json.dump(d, f, indent=2, ensure_ascii=False)
        os.replace(tmp, p)
        break
    except Exception:
        time.sleep(0.5)
PY
}

for i in $(seq 1 8); do
  echo "=== Попытка $i/8 ($(date)) ==="
  OUT="$(opencode run "$1" 2>&1)"
  printf '%s\n' "$OUT"

  # Если агент уже выдал отчёт/коммит/валидацию — считаем задачу выполненной и выходим,
  # даже если в самом конце мелькнула ошибка лимита.
  if printf '%s\n' "$OUT" | grep -qE "VALIDATION OK|VERIFY: [0-9]+ levels checked|Коммит:|git commit"; then
    echo ">>> Найден отчёт/коммит: задача выполнена, выходим."
    break
  fi

  if printf '%s\n' "$OUT" | grep -qE "Free usage limit reached|You've used today's free messages|usage limit|429|rate limit"; then
    echo ">>> Лимит на текущем ключе. Переключаю..."
    rotate_keys
    sleep 1
  else
    echo ">>> Готово."
    break
  fi
done
