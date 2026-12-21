# Постоянный URL для Qwen 4B (бесплатно, без вашего участия после настройки)

Итог: телефон ходит на **один и тот же HTTPS-адрес**, который не меняется при
перезапусках Codespace и не требует, чтобы вы каждый раз смотрели логи.

## Цепочка

```
телефон ──HTTPS──▶ https://<ваш-домен>/qwen/v1/chat/completions   (Cloudflare Worker, постоянный URL)
                     │  ✓ проверяет ключ  ✓ только /v1/chat/completions, /v1/models, /api/tags
                     ▼
                   именованный Cloudflare-туннель "qwen-ollama" (постоянное имя, конфиг в Cloudflare)
                     ▼
                   Codespace: relay.py :8787  (проверяет тот же ключ)
                     ▼
                   Ollama 127.0.0.1:11434 ── qwen3:4b
```

- **URL постоянный**, потому что его задаёт Worker на вашем домене, а не quick tunnel.
- **Туннель именованный** — тот же токен, то же имя; перезапуск Codespace меняет
  только внутреннюю машину, туннель сам переподключается.
- **Ключ** — secret `QWEN_API_KEY`; без `Authorization: Bearer <ключ>` ни Worker,
  ни relay не пустят.

## Что нужно один раз (одна команда + логин в браузере)

1. **Домен в Cloudflare** (бесплатный план): купите/делегируйте домен в Cloudflare
   (или используйте уже подключённый). Без домена Worker не навесить — это
   единственное, что нельзя обойти без денег.
2. **Логин в Cloudflare** (OAuth-страница, токен и zone_id сами лягут в секреты):

   ```bash
   bash qwen-vm/cloudflare-login.sh
   ```

   Откройте напечатанный URL, войдите, выберите зону. Скрипт сохранит
   `CF_API_TOKEN` и `CF_ZONE_ID` в секреты репозитория.
3. **Ключ API** (уже сгенерирован вами ранее либо создайте заново):

   ```bash
   gh secret set QWEN_API_KEY -R gggbro216-sketch/- --body "$(openssl rand -hex 24)"
   ```
4. (Опционально) поддомен вместо apex: `gh variable set QWEN_HOST -R gggbro216-sketch/- --body "qwen.ваш-домен"`.
5. Запустить workflow **Qwen 4B stable URL** (`gh workflow run "Qwen 4B stable URL" -R gggbro216-sketch/-`).

Повторять это не нужно — workflow идемпотентен: туннель `qwen-ollama`
переиспользуется, Worker передеплоивается на тот же маршрут, DNS-запись
создаётся один раз.

## Что происходит при перезапуске Codespace

Codespace «засыпает» после 30 минут простоя. Чтобы вернуть endpoint:

- **Вручную**: запустить **Qwen 4B stable URL** (или **Qwen 4B Codespace** для
  временного URL) — ~1–2 минуты, модель и Ollama уже в Codespace.
- **Само**: добавьте в Codespace keep-alive (см. ниже) или дергайте workflow по
  расписанию (`.github/workflows/qwen-keepalive.yml`), если хотите, чтобы URL
  был жив максимально часто.

URL при этом не меняется никогда.

## Keep-alive (по желанию)

`qwen-keepalive.yml` по cron поднимает Codespace (start) и проверяет
`https://<домен>/qwen/v1/models` с ключом — так Codespace реже засыпает в те
часы, когда он вам нужен. Бесплатный лимит: 120 core-hours/месяц —
4-vCPU Codespace ≈ 4 core-hours/час, 2-vCPU ≈ 2 core-hours/час.

## Проверка

```bash
KEY=<QWEN_API_KEY>
curl https://<ваш-домен>/qwen/v1/chat/completions \
  -H "Authorization: Bearer $KEY" -H 'Content-Type: application/json' \
  -d '{"model":"qwen3:4b","stream":false,"messages":[{"role":"user","content":"Привет!"}]}'
```

Без ключа:

```bash
curl -s -o /dev/null -w '%{http_code}\n' https://<ваш-домен>/qwen/v1/models   # 401
```

## Сейчас (временный URL, уже работает)

Пока Cloudflare не подключён, доступен quick tunnel на relay:

```
Base URL: https://amplifier-quick-member-lincoln.trycloudflare.com/v1
API key:  secret QWEN_API_KEY
Model:    qwen3:4b
```

Эндпоинт проверяет ключ: без `Authorization` → 401, с ключом → 200.
Quick tunnel живёт, пока Codespace не заснёт; после сна URL поменяется —
этот файл и есть «постоянная» схема.
