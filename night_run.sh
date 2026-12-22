#!/data/data/com.termux/files/usr/bin/bash
cd ~/GRAVION || exit 1
termux-wake-lock 2>/dev/null || true
LOG="$HOME/GRAVION/night.log"
: > "$LOG"

git add -A >/dev/null 2>&1
git commit -m "pre-night checkpoint" >> "$LOG" 2>&1 || true

FILES=(NIGHT_1_MENU_HUD_CHAR.md NIGHT_2_LEVELS.md NIGHT_3_BOSSES.md NIGHT_4_AUDIO_POLISH_QA.md)

for f in "${FILES[@]}"; do
  echo "===== START $f $(date) =====" | tee -a "$LOG"
  for attempt in 1 2; do
    echo ">>> Попытка $attempt для $f ($(date))" >> "$LOG"
    timeout 2700 opencode run "Прочитай $f, MASTER_PROMPT.md, PROJECT_STATUS.md, TASK_LOG.md, KNOWN_ISSUES.md и референсы в refs/. Выполни ВСЕ пункты $f последовательно до конца файла, не жди подтверждений. Не запускай Godot через proot/headless. После изменений прогони python3 tools/validate_project.py и python3 tools/verify_levels.py, обнови документацию и сделай git commit." >> "$LOG" 2>&1
    rc=$?
    echo ">>> exit code $rc" >> "$LOG"
    if [ $rc -eq 0 ] || [ $rc -eq 124 ]; then
      break
    fi
  done
  git add -A >> "$LOG" 2>&1
  git commit -m "night: complete $f" >> "$LOG" 2>&1 || true
  echo "===== DONE $f $(date) =====" | tee -a "$LOG"
done
echo "NIGHT RUN COMPLETE $(date)" | tee -a "$LOG"
termux-wake-unlock 2>/dev/null || true
