#!/data/data/com.termux/files/usr/bin/bash
CFG="$HOME/.config/opencode/opencode.json"
LOG="$HOME/GRAVION/.oc_out.log"
PROMPT="$1"
cd ~/GRAVION || exit 1

rotate_key() {
python3 - "$CFG" << 'PY'
import json, os, sys, time
p = sys.argv[1]
for _ in range(8):
    try:
        with open(p, encoding='utf-8') as f:
            d = json.load(f)
        for pl in d.get("plugin", []):
            if isinstance(pl, list) and pl[0] == "opencode-failover":
                k = pl[1]["providers"]["opencode"]["keys"]
                if len(k) > 1:
                    k.append(k.pop(0))
                    print(">>> Ключ переключён на:", k[0][:18] + "...")
        tmp = p + ".tmp"
        with open(tmp, "w", encoding='utf-8') as f:
            json.dump(d, f, indent=2, ensure_ascii=False)
        os.replace(tmp, p)
        break
    except Exception:
        time.sleep(0.4)
PY
}

for i in $(seq 1 10); do
  echo "=== Попытка $i/10 ($(date)) ==="
  : > "$LOG"

  if [ "$i" -eq 1 ]; then
    opencode run "$PROMPT" 2>&1 | tee "$LOG"
  else
    opencode run -c "Лимит на прошлом ключе сменился. Продолжи выполнение POLISH_TASK_5.md (пункты 4–6) с того места, где остановился, не начинай задачу заново. В конце прогони валидаторы, обнови документацию и сделай git commit." 2>&1 | tee "$LOG"
  fi

  # Если лимита в выводе нет — прогон завершился сам, выходим
  if ! grep -qE "Free usage limit reached|used today's free messages|usage limit" "$LOG"; then
    echo ">>> Прогон завершён без ошибки лимита."
    break
  fi

  echo ">>> Снова лимит, меняю ключ и продолжаю..."
  rotate_key
  sleep 1
done
