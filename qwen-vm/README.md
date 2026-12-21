# Qwen 3 4B на своей виртуальной машине (Ollama + OpenAI-совместимый API)

Этот каталог разворачивает **постоянный HTTP endpoint** с моделью `qwen3:4b`
(Qwen3 4B, Q4_K_M ≈ 2.6 ГБ) на любой Linux-VM (VPS, Hetzner, Oracle Cloud, домашний сервер).
Ollama отдаёт OpenAI-совместимый API `/v1/chat/completions` и `/v1/models`,
а nginx спереди закрывает его ключом `Authorization: Bearer <QWEN_API_KEY>`.

Почему не GitHub Actions: раннер GitHub — одноразовая контейнерная машина,
она живёт минуты и недоступна снаружи. Постоянный endpoint нужно ставить на VM.

## Что нужно от VM

| Параметр | Минимум | Комфортно |
|---|---|---|
| CPU | 4 vCPU (AVX2) | 8 vCPU |
| RAM | 6 ГБ | 8–12 ГБ |
| Диск | 10 ГБ свободно | 20 ГБ (кэш моделей) |
| ОС | Ubuntu 22.04/24.04, Debian 11/12 | — |
| GPU | не обязателен | NVIDIA ≥ 6 ГБ VRAM (Ollama подхватит CUDA сам) |

На 4 vCPU без GPU ответ на короткий вопрос занимает ~5–20 с (первый запуск дольше:
модель грузится в RAM ~20–40 с). С GPU — меньше секунды.

## Установка (5 минут)

```bash
# на VM
sudo apt-get update && sudo apt-get install -y git
sudo git clone https://github.com/gggbro216-sketch/-.git /opt/qwen-vm
cd /opt/qwen-vm

# 1. конфиг
sudo cp qwen-vm/config.env.example qwen-vm/config.env
sudo nano qwen-vm/config.env        # задайте QWEN_API_KEY (или оставьте пустым — сгенерируется)

# 2. установка: Ollama + systemd + модель + nginx с Bearer-ключом
sudo bash qwen-vm/install.sh
```

`install.sh` напечатает сгенерированный `QWEN_API_KEY` — впишите его в
`qwen-vm/config.env` и передайте клиентам.

### Открыть порт

По умолчанию nginx слушает `8080`. Откройте его в security group / firewall VM
(`ufw allow 8080/tcp` или правило облака). Лучше поставить перед nginx
Cloudflare Tunnel / Caddy с HTTPS и не светить порт в интернет.

### Docker-вариант (если не хочется systemd)

```bash
cd /opt/qwen-vm
docker compose -f qwen-vm/docker-compose.yml up -d
docker exec qwen-ollama ollama pull qwen3:4b
```
В этом случае ключ не проверяется — ставьте перед контейнером свой reverse proxy
или слушайте только `127.0.0.1`.

## Проверка

```bash
export QWEN_BASE=http://127.0.0.1:8080/v1
export QWEN_API_KEY=<ключ из config.env>
bash qwen-vm/test-call.sh "Привет! Ответь одним предложением."
```

Или вручную:

```bash
curl -s http://<VM_IP>:8080/v1/chat/completions \
  -H "Authorization: Bearer $QWEN_API_KEY" -H 'Content-Type: application/json' \
  -d '{"model":"qwen3:4b","messages":[{"role":"user","content":"2+2?"}]}'
```

## Использование из других проектов (OpenAI SDK)

```python
from openai import OpenAI
client = OpenAI(base_url="http://<VM_IP>:8080/v1", api_key="<QWEN_API_KEY>")
r = client.chat.completions.create(
    model="qwen3:4b",
    messages=[{"role": "user", "content": "Напиши SQL-запрос ..."}],
)
print(r.choices[0].message.content)
```

Стриминг: добавьте `"stream": true` — nginx в конфиге уже с `proxy_buffering off`.

## Автогенерация сообщений коммитов

```bash
git config core.hooksPath qwen-vm/githooks
export QWEN_BASE=http://<VM_IP>:8080/v1 QWEN_API_KEY=<ключ>
git commit            # хук предложит сообщение от qwen (можно отредактировать)
QWEN_COMMIT_HOOK=0 git commit   # отключить на один раз
```

## Эксплуатация

```bash
sudo systemctl status qwen-ollama
sudo journalctl -u qwen-ollama -f            # логи
curl -s localhost:8080/v1/models -H "Authorization: Bearer $QWEN_API_KEY"
sudo systemctl restart qwen-ollama           # после смены config.env
```

- Модель переживает перезагрузки VM (`OLLAMA_KEEP_ALIVE=30m` держит её в RAM).
- Хранилище: `/var/lib/qwen/.ollama` (каталоги `models/`).
- Сменить модель: правьте `QWEN_MODEL` в `config.env`, затем
  `sudo bash qwen-vm/install.sh` (он дотянет новый тег) или `bash qwen-vm/pull-model.sh`.
- Обновить Ollama: `curl -fsSL https://ollama.com/install.sh | sh && sudo systemctl restart qwen-ollama`.
- Удалить: `sudo systemctl disable --now qwen-ollama`, удалить
  `/etc/systemd/system/qwen-ollama.service` и `/etc/nginx/conf.d/qwen.conf`.

## Безопасность

- Ключ передаётся как `Authorization: Bearer <QWEN_API_KEY>`; nginx отвечает `401`
  всем остальным. Сгенерированный ключ — 48 hex-символов.
- Не выставляйте `QWEN_LISTEN=0.0.0.0` с пустым `QWEN_API_KEY`.
- Модель ничего не отправляет наружу: весь инференс локальный на VM.
