#!/data/data/com.termux/files/usr/bin/bash
cd ~/GRAVION || exit 1

MAX_ITERS=40
i=1

while [ $i -le $MAX_ITERS ]; do
  echo "===== AUTOPILOT ITERATION $i ($(date)) =====" | tee -a autopilot.log

  if [ -f PROJECT_STATUS.md ] && grep -qE "STATUS:[[:space:]]*(COMPLETE|BLOCKED)" PROJECT_STATUS.md; then
    echo "Stop condition reached:" | tee -a autopilot.log
    grep -E "STATUS:" PROJECT_STATUS.md | tee -a autopilot.log
    break
  fi

  opencode run "Режим АВТОПИЛОТ. Ты в корне проекта ~/GRAVION. Прочитай MASTER_PROMPT.md, AUTOPILOT_RULES.md, SKILLS.md, PROJECT_STATUS.md, TASK_LOG.md, KNOWN_ISSUES.md, проверь git log -n 5 и изучи все картинки refs/*.png. Продолжи разработку GRAVION с первой незавершённой подзадачи и выполняй подряд столько, сколько позволяют лимиты и контекст. После каждого блока обновляй PROJECT_STATUS.md, TASK_LOG.md, KNOWN_ISSUES.md и делай git add . && git commit. Не жди команд пользователя. Если всё завершено или упёрся в реальный блокер — напиши STATUS: COMPLETE или STATUS: BLOCKED в PROJECT_STATUS.md." \
    2>&1 | tee -a autopilot.log

  echo "Iteration $i finished. Sleeping 5s..." | tee -a autopilot.log
  sleep 5
  i=$((i + 1))
done

echo "Autopilot loop ended." | tee -a autopilot.log
