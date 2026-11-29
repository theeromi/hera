# HERA: Homelab Environment & Resource Assistant

> A self-hosted AI assistant for your homelab. It runs on your own hardware, talks to your
> local Ollama (with an optional cloud fallback), and is configured from a web console.
> Built in public by [CodeWithRomi](https://www.youtube.com/@CodeWithRomii), episode by episode.

HERA reads the state of your machines over SSH, answers questions about them, and can propose
a small, allowlisted set of Docker actions that only run after you approve them. Chat goes to
any OpenAI-compatible provider. Conversations, memory and action proposals are stored locally.

## Features

- 🖥️ **Rack-console web UI**: chat, a live homelab view, settings
- 🔌 **Bring your own AI**: anything OpenAI-compatible (Ollama, Groq, OpenAI...)
- ♻️ **Automatic fallback**: tries providers by priority and moves on when one fails
- 🩹 **Self-healing local model**: if an Ollama model starts answering with only question marks,
  HERA reloads it and asks again, then falls back to the next provider
- ⚙️ **Configure from the UI**: add, edit, test, switch off and prioritize providers
- 🧭 **Model picker**: lists the models a provider offers your key, with free and local ones tagged
- 📝 **Formatted replies**: bold, lists, code blocks and links, rendered safely
- 📱 **Works on a phone**: the console switches to a mobile layout
- 🎨 **Rebrandable**: change the name and accent color in Settings
- ✅ **Approval-gated Docker actions**: start, stop or restart a known container
- 🧠 **Persistent conversations and memory**, stored in HERA's data folder
- 🐳 **One Docker image** for ARM (Raspberry Pi) and x86

## Repo layout

```
hera/
├── Dockerfile                one image: backend + console on :8787, data in /data
├── docker-compose.yml        pulls ghcr.io/theeromi/hera, mounts ./data and HERA's SSH key
├── .env.example              your user, key path and ids for docker-compose.yml
├── .github/workflows/        builds, smoke-tests and publishes the image (amd64 + arm64)
├── scripts/
│   ├── hera-setup-host.sh    makes HERA's SSH key and copies it to the hosts it should read
│   └── hera-ctl.sh           start/stop/status for running without Docker (dev mode)
├── backend/
│   ├── package.json          the version number, plus express + cors; tsx/tsc for dev and build
│   ├── tsconfig.json
│   ├── .env.example          template only (.env is NOT loaded, see Configuration)
│   └── src/
│       ├── server.ts         Express app and HTTP endpoints
│       ├── aiRouter.ts       provider routing, tools, fallback, model list
│       ├── actionEngine.ts   checks proposals and runs approved actions
│       ├── conversationStore.ts  conversation history
│       ├── memoryStore.ts    HERA's memory (HERA.md) and skills
│       ├── settingsStore.ts  settings in settings.json
│       └── connectors/       host list, SSH reads and Docker actions
└── frontend/
    └── index.html            the whole console: no build step, no dependencies
```

Not in git (see [`.gitignore`](.gitignore) and [`backend/.gitignore`](backend/.gitignore)):
`node_modules/`, `dist/`, `.env` files, ZIP archives, `backend/data/` and the Docker `data/`
folder. The data folder holds provider API keys, host addresses, conversations, action history
and memory. Never commit it.

## Requirements

- Docker with Docker Compose
- At least one OpenAI-compatible AI provider: a local [Ollama](https://ollama.com) and/or a
  cloud API key

## Quick start (Docker)

HERA runs as one small container that serves the web console and the backend on port `8787`.
The image is `ghcr.io/theeromi/hera`, built for arm64 (Raspberry Pi) and amd64.

1. **Get the repo and give HERA its SSH key** (once, on the machine that will run HERA). The
   setup script makes `~/.ssh/hera_key` and copies it to each host you want HERA to read:
   ```bash
   git clone https://github.com/theeromi/hera.git && cd hera
   ./scripts/hera-setup-host.sh
   ```
   A container can't look at its own host directly, so HERA reads this machine over SSH too.
   Add HERA's key to this machine once:
   ```bash
   cat ~/.ssh/hera_key.pub >> ~/.ssh/authorized_keys
   ```

2. **Make a folder for HERA** and fill in `.env`:
   ```bash
   mkdir -p ~/hera-docker/data
   cp docker-compose.yml .env.example ~/hera-docker/
   cd ~/hera-docker && cp .env.example .env
   nano .env    # your user, the full path to the key, and the output of id -u / id -g
   ```
   Use full paths in `.env`. With `sudo docker compose`, `~` and `$USER` point at root, not you.

3. **Start it:**
   ```bash
   docker compose up -d
   ```
   Open `http://<this-machine>:8787`, then go to **Settings → AI Providers**. Point HERA at your
   Ollama (base URL `http://YOUR-OLLAMA-IP:11434/v1`, a model such as `qwen2.5:14b`, API key
   `ollama`), press **Test**, then **Add provider**. Add a cloud provider with a higher priority
   number to get automatic fallback. **List models** shows what a provider offers your key; tick
   *free and local only* to hide paid ones. **Edit** a saved provider to change its model or
   address (leave the key blank to keep the saved one).

4. **Tell HERA which hosts to read.** On first run HERA creates a single entry for the machine
   it runs on. Add the others to `data/hosts.json` (then restart the container) or send the
   whole list to `PUT /hosts`:
   ```json
   [
     { "id": "local", "name": "pi", "user": "pi", "address": "localhost", "port": 22,
       "keyPath": "/home/pi/.ssh/hera_key", "isLocal": true, "enabled": true, "policy": "guarded" },
     { "id": "nas", "name": "NAS", "user": "admin", "address": "192.168.1.50", "port": 22,
       "keyPath": "/home/pi/.ssh/hera_key", "isLocal": false, "enabled": true, "policy": "readonly" }
   ]
   ```
   `policy` decides what HERA may do on a host: `readonly` refuses every action, while `guarded`
   (the default) and `sandbox` allow actions after you approve them.

**Upgrade:** `docker compose pull && docker compose up -d`. Your settings stay in `./data`.

To build the image yourself instead of pulling it, uncomment `build: .` in `docker-compose.yml`
and run `docker compose up -d --build` from a clone of this repo.

### Moving from `hera-ctl.sh` (dev mode) to Docker

Your settings, hosts, conversations and memory are in `~/hera/backend/data`. Copy them over, stop
the old processes and start the container:

```bash
cp -a ~/hera/backend/data/. ~/hera-docker/data/
~/hera/scripts/hera-ctl.sh stop
cd ~/hera-docker && docker compose up -d
```

Hosts you set up before keep their saved key path (`/home/<you>/.ssh/hera_key`). Inside the
container HERA uses the mounted key whenever that path doesn't exist, so nothing needs
re-entering. The console moves from port `8080` to `8787`.

## Running without Docker

```bash
cd backend
npm install
npm run dev          # tsx watch; or: npm run build && npm start
```

Then open `frontend/index.html` directly, serve the `frontend/` folder with any static server,
or set `HERA_FRONTEND_DIR` to that folder so the backend serves it at `/`.
`scripts/hera-ctl.sh start` does all of this in the background (backend on `8787`, console on
`8080`).

## Configuration

**Providers, appearance and the system prompt are set in the UI** and saved to `settings.json`
in the data folder. Under Docker that folder is `./data` next to `docker-compose.yml`, so it
survives upgrades. It is *not* the `backend/data/` folder in your working tree.

The data folder holds `settings.json`, `hosts.json`, `conversations.json`, `actions.json`,
`memory/HERA.md`, `skills/` and (under Docker) `known_hosts`.

Environment variables:

| Variable | Default | Purpose |
|---|---|---|
| `PORT` | `8787` | Port the backend listens on |
| `HERA_DATA_DIR` | `data` in the folder the backend starts from (`/data` in the image) | Where everything above is stored |
| `HOMELAB_CACHE_TTL_MS` | `60000` | How long a homelab read is reused before HERA reads the hosts again |
| `LOCAL_AI_BASE_URL` | `http://YOUR-OLLAMA-HOST:11434/v1` | First local provider, only used before `settings.json` exists |
| `LOCAL_AI_MODEL` | `qwen2.5:14b` | That provider's model, same rule |

Docker adds these (optional outside Docker; `docker-compose.yml` sets them):

| Variable | Set by compose to | Purpose |
|---|---|---|
| `HERA_FRONTEND_DIR` | `/app/frontend` (in the image) | Serve the console at `/` on the backend's port |
| `HERA_SSH_KEY` | `/keys/hera_key` | Key used when a host's saved key path doesn't exist |
| `HERA_KNOWN_HOSTS` | `/data/known_hosts` | Where remembered host keys are kept |
| `HERA_LOCAL_SSH_HOST` | `host.docker.internal` | Read the "local" host over SSH instead of inside the container |
| `HERA_LOCAL_SSH_USER` | `HERA_HOST_USER` from `.env` | User for that SSH login |
| `HERA_LOCAL_SSH_PORT` | not set (port `22`) | Port for that SSH login |

⚠️ **`.env` files are not loaded by the backend.** `dotenv` is listed as a dependency but never
imported, so set these in the real environment (`docker-compose.yml` does this with
`environment:`; Compose itself reads the `.env` next to it). Once `settings.json` exists, the two
`LOCAL_AI_*` values are ignored and the UI is the only source of truth.

## API

| Method | Path | Purpose |
|---|---|---|
| `GET` | `/health` | Liveness check, with HERA's version |
| `GET` | `/status` | Providers (keys left out) and their last known health |
| `GET` | `/settings` | Full settings, **including provider API keys** |
| `PUT` | `/settings` | Replace settings |
| `POST` | `/providers/test` | Ping one provider (the Settings **Test** button) |
| `POST` | `/providers/models` | The models a provider offers this key (the **List models** button) |
| `POST` | `/chat` | `{ messages: [...] }` → routed reply |
| `GET`, `POST` | `/conversations` | List or create conversations |
| `GET`, `DELETE` | `/conversations/:id` | Read or delete a conversation |
| `POST` | `/conversations/:id/messages` | Add a message and get HERA's reply |
| `GET` | `/actions` | List action proposals; optional `?status=pending` |
| `POST` | `/actions/:id/approve` | Approve and run an allowlisted action |
| `POST` | `/actions/:id/deny` | Deny a pending action |
| `GET`, `PUT` | `/memory` | Read or update `memory/HERA.md` |
| `GET`, `PUT` | `/hosts` | Read or replace the host list |
| `POST` | `/hosts/test` | Test one SSH host connection |
| `GET` | `/homelab` | Read host state; `?force=1` reads the hosts again |
| `POST` | `/homelab/refresh` | Read the hosts again now |

## Architecture

```
Web console  ──►  HERA backend  ──►  AI providers
 (chat, settings,      │             local Ollama, cloud fallback
 homelab, approvals)   ├── SSH host reads
                       └── approved Docker actions
```

The backend does the work; the web console is its first client. Later episodes can add more
integrations, such as Proxmox, webhooks and dashboard sync.

## Security notes

HERA is a **trusted-LAN** service. Do not expose it to the internet:

- There is **no login** on any endpoint. Anyone who can reach port `8787` can read or change
  settings, memory and hosts, and can approve pending actions.
- `GET /settings` returns provider API keys in plain text.
- CORS is wide open (`cors()` with no options).
- Keys are stored unencrypted in `settings.json`.
- Docker actions are limited to `start`, `stop` and `restart`. HERA checks the host and container
  when it proposes an action and again when you approve it, and refuses on `readonly` hosts.
  This is an application guard, not a replacement for network access controls.

Keep port `8787` off the internet, and keep the data folder out of git.

## Versions

The version lives in one place: `backend/package.json`. The backend reads it for `/health`, and
the console shows it at the bottom of the side rail, at the bottom of Settings and on the chat's
boot line. To release: bump that version, merge to `main`, then tag the merge `vX.Y.Z`. The image
build checks that the tag matches `package.json` and publishes `X.Y.Z`, `X.Y` and `latest`.

## Roadmap

- **Ep 1**: console, chat and provider config ✅
- **Ep 2**: HERA sees your homelab (read-only overview) ✅
- **Ep 3**: Docker connector, conversations, memory, approval-gated actions ✅
- **Next**: Proxmox connector (VMs, approval-gated)
- **Later**: webhooks, dashboard sync, proactive alerts, voice and more integrations

## Safety principles

HERA never takes a destructive action without your explicit approval. The AI decides *what to
propose*; connector code runs only *allowed* actions. If HERA is unsure, it asks first.

## License

[MIT](LICENSE): fork it, rebrand it, make it yours.
