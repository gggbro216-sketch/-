# Qwen 3 4B в GitHub Codespace (доступ с телефона через API)

Рабочий путь без своей VM: Codespace в этом репозитории + Ollama + `cloudflared`.
Ключ должен быть classic PAT со scope **codespace** (Fine-grained для Codespaces не годится).

## Запуск (2 шага)

### 1. Создайте Codespace (можно из API)

```bash
TOKEN=<ghp_... со scope codespace>
curl -s -X POST https://api.github.com/repos/gggbro216-sketch/-/codespaces \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"machine":"basicLinux32gb","ref":"main"}'
# → {"name":"<codespace-name>","state":"Provisioning",...}
# подождите ~30-60 с: state станет Available
```

Или в браузере: Code → Codespaces → New codespace (branch `main`).

### 2. Запустите workflow `Qwen 4B (Codespace)`

Actions → **Qwen 4B (Codespace)** → *Run workflow* → input `codespace` = `<codespace-name>`.

Workflow по SSH зайдёт в Codespace, поставит Ollama, скачает `qwen3:4b`
(~2.6 ГБ), поднимет `cloudflared` quick tunnel и напишет в Summary:

```
Base URL: https://<random>.trycloudflare.com/v1
Model:    qwen3:4b
```

## Телефон

Любой OpenAI-клиент (ChatBox, Jan, Open WebUI, Termux):

| Поле | Значение |
|---|---|
| Base URL | `https://<random>.trycloudflare.com/v1` |
| API key | пусто / любой |
| Model | `qwen3:4b` |

Проверка:

```bash
curl https://<random>.trycloudflare.com/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model":"qwen3:4b","messages":[{"role":"user","content":"Привет"}]}'
```

## Ограничения

- Codespace засыпает через **30 минут простоя**. После пробуждения туннель
  и URL меняются — повторно запустите workflow (Ollama и модель уже на месте,
  повторный запуск занимает ~1 минуту).
- Машина `basicLinux32gb`: 2 vCPU, 8 ГБ RAM. `qwen3:4b` отвечает ~10–30 с на вопрос.
- Quick tunnel открыт в интернет без ключа — не публикуйте ссылку.
- Free plan: 120 core-hours/месяц. Один Codespace 2 vCPU ≈ 2 core-hours/час,
  т.е. ~60 часов в месяц; модель (~2.6 ГБ) хранится в Codespace и не качается заново.
- Если Codespace недоступен в аккаунте, есть только платный/рабочий путь — своя VM
  ([README.md](README.md)) или GitHub Models ([README-github-models.md](README-github-models.md)).
