# -

## Qwen 3 4B на своей виртуальной машине

В каталоге [`qwen-vm/`](qwen-vm/README.md) — скрипты, которые разворачивают
постоянный OpenAI-совместимый HTTP-endpoint с моделью **qwen3:4b** (Qwen3 4B)
на вашей VM через Ollama + systemd + nginx с Bearer-ключом:

```bash
sudo git clone https://github.com/gggbro216-sketch/-.git /opt/qwen-vm
cd /opt/qwen-vm && sudo cp qwen-vm/config.env.example qwen-vm/config.env
sudo bash qwen-vm/install.sh
```

Подробности: [qwen-vm/README.md](qwen-vm/README.md).

## Постоянный URL Qwen 4B

`qwen-vm/README-stable-url.md` — схема с Cloudflare Worker + именованным туннелем
(URL не меняется), а `qwen-vm/README-codespace.md` — быстрый временный quick tunnel.
