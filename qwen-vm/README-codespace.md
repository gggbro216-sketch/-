# Qwen 3 4B на GitHub Codespace — рабочая схема

Проверено 21.12.2026: Codespace `crispy-space-orbit-gx9pg9pv446f9jwq` (репозиторий `-`),
Ollama + `qwen3:4b` + cloudflared quick tunnel.

## Как это устроено

```
телефон ──HTTPS──▶ https://<name>.trycloudflare.com/v1  ──▶  Codespace:11434 (Ollama) ──▶ qwen3:4b
```

- Модель крутится в GitHub Codespace (2–4 vCPU, 8–16 ГБ RAM), Ollama отдаёт
  OpenAI-совместимый API на `:11434`.
- `cloudflared` (quick tunnel) пробрасывает 11434 наружу через HTTPS.
- Secure key: **classic PAT** со scope `codespace` (fine-grained не подходит
  для Codespaces). Он лежит в секрете `GH_PAT` этого репозитория.
- GitHub Actions workflow `Qwen 4B Codespace` (`.github/workflows/qwen.yml`)
  делает всё сам: находит Codespace, дожидается `Available`, заходит по
  `gh codespace ssh`, запускает `qwen-vm/remote-ollama.sh` (Ollama + pull qwen3:4b
  + cloudflared) и пишет URL в Summary запуска.

## Первый запуск (делается один раз)

```bash
# 1. создать Codespace (или в браузере: Code → Codespaces → New)
curl -s -X POST https://api.github.com/repos/gggbro216-sketch/-/codespaces \
  -H "Authorization: Bearer <ghp_...>" -H 'Content-Type: application/json' \
  -d '{"machine":"basicLinux32gb","ref":"main"}'      # → name в ответе
# (в профиле Free доступен basicLinux32gb; standardLinux32gb — платный core-hours)

# 2. положить PAT в секрет (один раз)
gh secret set GH_PAT -R gggbro216-sketch/- --body "<ghp_...>"

# 3. запустить
gh workflow run "Qwen 4B Codespace" -R gggbro216-sketch/- \
  -f codespace="<codespace-name>"
```

URL появится в step summary запуска: `https://<...>.trycloudflare.com/v1`.

## Телефон

| Поле | Значение |
|---|---|
| Base URL | `https://<...>.trycloudflare.com/v1` |
| API key | пусто / любой |
| Model | `qwen3:4b` |

```bash
curl https://<...>.trycloudflare.com/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model":"qwen3:4b","think":false,"stream":false,
       "messages":[{"role":"user","content":"2+2? Ответь одним числом."}]}'
```

Для быстрых ответов передавайте `"think": false` — иначе Qwen3 пишет длинную
цепочку рассуждений (на 2 vCPU это ~1–2 минуты на короткий вопрос).

## Особенности и ограничения

- Codespace засыпает через **30 минут простоя**, после пробуждения туннель
  и URL меняются → просто перезапустите workflow (Ollama и модель уже стоят,
  повторный запуск ~1 минута).
- Quick tunnel открыт в интернет без ключа. Ссылку не публикуйте; Codespace
  можно остановить: `gh api -X POST https://api.github.com/user/codespaces/<name>/stop`.
- GitHub Free: 120 core-hours/месяц. basic (2 vCPU) ≈ 2 core-hours/час, standard
  (4 vCPU) ≈ 4 core-hours/час. Модель (~2.5 ГБ) хранится в Codespace и не качается заново.
- Скрипт `qwen-vm/install.sh` (nginx + Bearer-ключ) — для постоянной VM с systemd;
  на VM-эндпоинте отдаётся `/v1/...` на порту 8080 (см. `qwen-vm/README.md`).
- `gh codespace ssh` на первом шаге после свежего туннеля может получить
  `Could not resolve host: *.trycloudflare.com` — это нормально, DNS у
  trycloudflare расходится 10–40 с, workflow это пережидает и проверяет `/api/tags`.
