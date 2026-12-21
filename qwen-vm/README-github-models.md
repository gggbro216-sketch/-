# GitHub Models — LLM API с телефона без VM и Codespace

GitHub отдаёт OpenAI-совместимый endpoint прямо из аккаунта:

```
Base URL: https://models.github.ai/inference
Model:    <любая из каталога>  (см. https://github.com/marketplace/models)
```

Это тот самый «ИИ на их машине»: модель крутится на инфраструктуре GitHub,
вашему телефону остаётся только HTTPS-запрос. Работает с любого телефона,
без VPS, без Codespaces, без открытых портов.

## 1. Получите ключ с правом Models

Fine-grained token (не classic) с разрешением **Models: read**:

1. github.com → Settings → Developer settings → **Personal access tokens →
   Fine-grained tokens → Generate new token**.
2. Repository access: *No repositories* или этот репозиторий (для Models право
   `models: read` выдаётся на уровне аккаунта).
3. Permissions → Account permissions → **Models → Read-only**.
4. Сгенерировать и скопировать `github_pat_...`.

Скриптом можно так (нужен admin-токен с правом создавать PAT):

```bash
gh auth token            # должен быть classic с repo
bash qwen-vm/build-github-models-key.sh   # печатает новый github_pat_...
```

## 2. Проверка

```bash
curl -s https://models.github.ai/inference/chat/completions \
  -H "Authorization: Bearer $GITHUB_MODELS_TOKEN" \
  -H 'Content-Type: application/json' \
  -d '{"model":"openai/gpt-4o-mini","messages":[{"role":"user","content":"2+2?"}]}'
```

## 3. В приложении на телефоне

Любой OpenAI-совместимый клиент (ChatBox, Jan, Open WebUI, Termux):

| Поле | Значение |
|---|---|
| Base URL | `https://models.github.ai/inference` |
| API Key | `github_pat_...` |
| Model | из каталога, например `openai/gpt-4o-mini`, `deepseek/deepseek-r1`, `meta/llama-3.3-70b-instruct` |

## 4. Лимиты

- Бесплатные запросы в день/минуту зависят от аккаунта и модели
  (Rate limits видны на странице модели в marketplace).
- Токен действует до срока, указанного при создании (например 90 дней).
- Лимиты обходятся несколькими аккаунтами/токенами (это ваш аккаунт, не шарьте токен).

## 5. Важно: ответ должен быть JSON

Если на запрос приходит просто `OK` (HTTP 200, `content-type: text/plain`) —
это фильтр/заглушка сети (в РФ бывает), а не GitHub Models: такой ответ
приходит даже с заведомо неверным токеном и без него.
Настоящий ответ — JSON:

```json
{"id":"chatcmpl-...","object":"chat.completion","choices":[{"message":{"role":"assistant","content":"..."}}],...}
```

- Проверьте через VPN/другую сеть.
- Проверьте, что токен fine-grained с **Models: read**, и что запрос идёт на
  `https://models.github.ai/inference/chat/completions`.

## 6. Использование в GitHub Actions

Workflow может обращаться к Models через `permissions: models: read`
(`${{ secrets.GITHUB_TOKEN }}`), а для локальных вызовов или других репозиториев
сохраните токен как секрет:

```bash
gh secret set GITHUB_PAT -R gggbro216-sketch/-
```

## 7. «Qwen 4B» из GitHub

Среди бесплатных моделей GitHub Models есть и семейство Qwen (поиск по каталогу:
https://github.com/marketplace/models?query=qwen). Если нужной 4B нет,
прилагаемую `qwen-vm/` (Ollama) можно запустить на дешёвой VM, а Models
использовать как основную бесплатную опцию.
