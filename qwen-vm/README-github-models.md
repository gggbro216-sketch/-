| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |# GitHub Models — LLM API с телефона без VM и Codespace
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |GitHub отдаёт OpenAI-совместимый endpoint прямо из аккаунта:
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |```
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |Base URL: https://models.github.ai/inference
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |Model:    <любая из каталога>  (см. https://github.com/marketplace/models)
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |```
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |Это тот самый «ИИ на их машине»: модель крутится на инфраструктуре GitHub,
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |вашему телефону остаётся только HTTPS-запрос. Работает с любого телефона,
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |без VPS, без Codespaces, без открытых портов.
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |## 1. Получите ключ с правом Models
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |Fine-grained token (не classic) с разрешением **Models: read**:
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |1. github.com → Settings → Developer settings → **Personal access tokens →
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |   Fine-grained tokens → Generate new token**.
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |2. Repository access: *No repositories* или этот репозиторий (для Models право
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |   `models: read` выдаётся на уровне аккаунта).
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |3. Permissions → Account permissions → **Models → Read-only**.
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |4. Сгенерировать и скопировать `github_pat_...`.
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |Скриптом можно так (нужен admin-токен с правом создавать PAT):
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |```bash
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |gh auth token            # должен быть classic с repo
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |bash qwen-vm/build-github-models-key.sh   # печатает новый github_pat_...
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |```
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |## 2. Проверка
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |```bash
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |curl -s https://models.github.ai/inference/chat/completions \
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |  -H "Authorization: Bearer $GITHUB_MODELS_TOKEN" \
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |  -H 'Content-Type: application/json' \
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |  -d '{"model":"openai/gpt-4o-mini","messages":[{"role":"user","content":"2+2?"}]}'
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |```
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |## 3. В приложении на телефоне
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |Любой OpenAI-совместимый клиент (ChatBox, Jan, Open WebUI, Termux):
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` || Поле | Значение |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` ||---|---|
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` || Base URL | `https://models.github.ai/inference` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` || API Key | `github_pat_...` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` || Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |## 4. Лимиты
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |- Бесплатные запросы в день/минуту зависят от аккаунта и модели
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |  (Rate limits видны на странице модели в marketplace).
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |- Токен действует до срока, указанного при создании (например 90 дней).
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |- Лимиты обходятся несколькими аккаунтами/токенами (это ваш аккаунт, не шарьте токен).
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |## 6. Использование в GitHub Actions
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |Workflow может обращаться к Models через `permissions: models: read`
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |(`${{ secrets.GITHUB_TOKEN }}`), а для локальных вызовов или других репозиториев
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |сохраните токен как секрет:
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |```bash
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |gh secret set GITHUB_PAT -R gggbro216-sketch/-
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |```
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |## 7. «Qwen 4B» из GitHub
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |Среди бесплатных моделей GitHub Models есть и семейство Qwen (поиск по каталогу:
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |https://github.com/marketplace/models?query=qwen). Если нужной 4B нет,
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |прилагаемую `qwen-vm/` (Ollama) можно запустить на дешёвой VM, а Models
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |использовать как основную бесплатную опцию.
