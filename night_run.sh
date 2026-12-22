#!/data/data/com.termux/files/usr/bin/bash
cd ~/GRAVION || exit 1
termux-wake-lock 2>/dev/null || true

CFG="$HOME/.config/opencode/opencode.json"
LOG="$HOME/GRAVION/night.log"
: > "$LOG"

rotate_keys() {
python3 - "$CFG" << 'PY'
import json, os, sys, time
p = sys.argv[1]
for _ in range(6):
    try:
        with open(p, 'r', encoding='utf-8') as f:
            d = json.load(f)
        for pl in d.get("plugin", []):
            if isinstance(pl, list) and pl[0] == "opencode-failover":
                k = pl[1]["providers"]["opencode"]["keys"]
                if len(k) > 1:
                    k.append(k.pop(0))
                    print(">>> Ключ переключён на:", k[0][:18] + "...")
        tmp = p + ".tmp"
        with open(tmp, 'w', encoding='utf-8') as f:
            json.dump(d, f, indent=2, ensure_ascii=False)
        os.replace(tmp, p)
        break
    except Exception:
        time.sleep(0.4)
PY
}

FILES=(
  NIGHT_1_MENU_HUD_CHAR.md
  NIGHT_2_LEVELS.md
  NIGHT_3_BOSSES.md
  NIGHT_4_AUDIO_POLISH_QA.md
)

for f in "${FILES[@]}"; do
  echo "===== START $f $(date) =====" | tee -a "$LOG"

  for key_try in $(seq 1 10); do
    echo ">>> $f — попытка $key_try/10 ($(date))" | tee -a "$LOG"

    opencode run "Прочитай $f, MASTER_PROMPT.md, PROJECT_STATUS.md, TASK_LOG.md, KNOWN_ISSUES.md и референсы в refs/. Выполни ВСЕ пункты $f последовательно до конца файла, не жди подтверждений. Не запускай Godot через proot/headless. После изменений прогони python3 tools/validate_project.py и python3 tools/verify_levels.py, обнови документацию и сделай git commit." 2>&1 | tee -a "$LOG"
    rc=${PIPESTATUS[0]}

    if grep -qE "Free usage limit reached|used today's free messages|usage limit|rate limit" "$LOG"; then
      echo ">>> Лимит на текущем ключе, переключаю..." | tee -a "$LOG"
      rotate_keys
      sleep 2
      continue
    fi

    echo ">>> $f завершён (rc=$rc)" | tee -a "$LOG"
    break
  done

  git add -A >> "$LOG" 2>&1
  git commit -m "night: complete $f" >> "$LOG" 2>&1 || true
  echo "===== DONE $f $(date) =====" | tee -a "$LOG"
done

echo "NIGHT RUN COMPLETE $(date)" | tee -a "$LOG"
termux-wake-unlock 2>/dev/null || true
