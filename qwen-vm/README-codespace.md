# Qwen 3 4B в GitHub Codespace (доступ с телефона через API)

Бесплатный (Free plan: 120 core-hours/месяц) способ поднять OpenAI-совместимый
endpoint с моделью `qwen3:4b`, не имея своей VM.

## Запуск

1. Откройте действия репозитория: Actions → **Qwen 4B on Codespace** → *Run workflow*.
   Параметры: `model=qwen3:4b`, `destroy=false`.
2. Workflow создаст (или переиспользует) Codespace `qwen-4b` в этом репозитории,
   установит Ollama, скачает `qwen3:4b` (~2.6 ГБ) и поднимет `cloudflared` quick tunnel.
3. В лог и в Summary (вкладка Summary запуска) попадёт строка:
   ```
   Base URL: https://<random>.trycloudflare.com/v1
   ```
   Это и есть адрес API. Проверка:
   ```bash
   curl https://<random>.trycloudflare.com/v1/chat/completions \
     -H 'Content-Type: application/json' \
     -d '{"model":"qwen3:4b","messages":[{"role":"user","content":"Привет"}]}'
   ```

## Как пользоваться с телефона

- Любой OpenAI-совместимый клиент (ChatBox, Jan, Open WebUI, Termux + curl, Python openai):
  - Base URL: `https://<random>.trycloudflare.com/v1`
  - API key: пустой (quick tunnel без ключа) или любой
  - Model: `qwen3:4b`
- Или прямо в браузере: `https://<random>.trycloudflare.com` — Ollama отдаёт свой UI.

## Важные ограничения

- Codespace **засыпает через 30 минут простоя**; повторный запуск workflow
  поднимает его и пересоздаёт туннель (URL меняется — он хранится в логе запуска).
- Токен, который использует workflow, должен иметь scope `codespace`
  (у `GITHUB_TOKEN` он есть при `permissions: codespaces: write`).
- На `standardLinux32gb` (4 vCPU) ответ `qwen3:4b` занимает ~5–20 с, первый после
  старта дольше (загрузка модели).
- Quick tunnel доступен из интернета без пароля. Не публикуйте ссылку;
  при желании добавьте перед Ollama Basic Auth через nginx или просто дайте
  туннелю жить только нужное время (остановите Codespace: `gh codespace stop -c qwen-4b`).

## Если коды Codespaces недоступны

- GitHub Free: 120 core-hours/месяц + 15 ГБ хранилища — для 4B-модели (~2.6 ГБ)
  хватает на несколько дней в месяц; модель хранится в Codespace и не качается заново.
- Нужна своя VM — см. [README.md](README.md) в этой же папке (Ollama + nginx + Bearer-ключ).
