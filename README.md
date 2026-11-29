# HERA — Homelab Environment & Resource Assistant

> A self-hosted AI assistant for your homelab. Runs on your hardware, talks to
> your local Ollama (with an optional cloud fallback), and configures itself
> from a web console. Built in public, episode by episode.

HERA is a self-hosted assistant for monitoring a homelab and proposing a small,
allowlisted set of Docker actions. It routes chat to OpenAI-compatible providers,
reads host state over SSH, and persists conversations, memory, and pending action
proposals locally.

## Features

- 🖥️ **Rack-console web UI** — dashboard, chat, settings, integrations
- 🔌 **Bring your own AI** — anything OpenAI-compatible (Ollama, Groq, OpenAI…)
- ♻️ **Automatic fallback** — tries providers by priority, moves on when one fails
- ⚙️ **Configure from the UI** — add, edit, test, switch off, and prioritize providers; no file editing
- 🧭 **Model picker** — lists the models a provider offers your key, with free and local ones tagged
- 📱 **Works on a phone** — the console collapses to a mobile layout
- 🎨 **Rebrandable** — change the name and accent color in Settings
- 🐳 **Approval-gated Docker actions** — start, stop, or restart a known container
- 🧠 **Persistent conversations and memory** — stored in the backend data directory
- 🐳 **Self-hostable** — one `docker compose up`

## Repo layout

```
hera/
├── Dockerfile                one image: backend + console on :8787, data in /data
├── docker-compose.yml        pulls ghcr.io/theeromi/hera, mounts ./data and HERA's SSH key
├── .env.example              your user, key path and ids for docker-compose.yml
├── .github/workflows/        builds, smoke-tests and publishes the image (amd64 + arm64)
├── backend/
│   ├── package.json          express + cors; tsx/tsc for dev and build
│   ├── tsconfig.json
│   ├── .env.example          template (see "Configuration" — .env is NOT auto-loaded)
│   └── src/
│       ├── server.ts         Express app and HTTP endpoints
│       ├── aiRouter.ts       provider routing, native tools, and fallback
│       ├── actionEngine.ts   validates proposals and executes approved actions
│       ├── conversationStore.ts  persistent conversation history
│       ├── memoryStore.ts    operator memory and Docker skill defaults
│       ├── settingsStore.ts  settings persisted to data/settings.json
│       └── connectors/      SSH host inventory, status reads, Docker actions
└── frontend/
    └── index.html            the entire console — no build step, no dependencies
```

Not in git (see [`.gitignore`](.gitignore) and [backend/.gitignore](backend/.gitignore)):
`node_modules/`, `dist/`, `.env` files, ZIP archives, **`backend/data/`** and the Docker `data/` folder.
The data directory may contain provider keys, host addresses, conversations,
action history, and operator memory. Do not commit it.

## Requirements

- Docker + Docker Compose
- At least one OpenAI-compatible AI provider — a local [Ollama](https://ollama.com)
  instance and/or a cloud API key

## Quick start (Docker)

HERA runs as one small container that serves the web console and the backend on port `8787`.
The image is on `ghcr.io/theeromi/hera`, built for both ARM (arm64, Raspberry Pi) and x86 (amd64).

1. **Give HERA its SSH key** (once, on the machine that will run HERA). The setup script makes
   `~/.ssh/hera_key` and copies it to each host you want HERA to read:
   ```bash
   ./scripts/hera-setup-host.sh
   ```
   A container can't look at its own host directly, so HERA reads this machine over SSH too.
   Add HERA's key to this machine once:
   ```bash
   cat ~/.ssh/hera_key.pub >> ~/.ssh/authorized_keys
   ```

2. **Make a folder for HERA** with `docker-compose.yml` and `.env.example` from this repo in it:
   ```bash
   mkdir -p ~/hera-docker/data && cd ~/hera-docker
   cp .env.example .env    # then edit .env: your user, the full path to the key, id -u / id -g
   ```
   Use full paths in `.env`. With `sudo docker compose`, `~` and `$USER` point at root, not you.

3. **Start it:**
   ```bash
   docker compose up -d
   ```
   Open `http://<this-machine>:8787`, then **Settings → AI Providers**: point HERA at your Ollama
   (base URL `http://YOUR-OLLAMA-IP:11434/v1`, model e.g. `qwen2.5:14b`, API key `ollama`), press
   **Test**, then **Add provider**. Add a cloud provider with a higher priority number to get
   automatic fallback. **List models** shows what a provider offers your key; tick
   *free and local only* to hide paid ones. **Edit** a saved provider to change its model or
   address (leave the key blank to keep the saved one).

**Upgrade:** `docker compose pull && docker compose up -d`. Your settings stay in `./data`.

HERA creates a default local host entry on first run. Configure additional hosts through the
`/hosts` API and assign each a policy: `readonly` blocks actions, while `guarded` and `sandbox`
require operator approval. The default policy for hosts without an explicit value is `guarded`.

To build the image yourself instead of pulling it, uncomment `build: .` in `docker-compose.yml`
and run `docker compose up -d --build` from a clone of this repo.

### Moving from `hera-ctl.sh` (dev mode) to Docker

Your settings, hosts, conversations and memory are in `~/hera/backend/data`. Copy them over, stop
the old processes, start the container:

```bash
cp -a ~/hera/backend/data/. ~/hera-docker/data/
~/hera/scripts/hera-ctl.sh stop
cd ~/hera-docker && docker compose up -d
```

Hosts you set up before keep their saved key path (`/home/<you>/.ssh/hera_key`); inside the
container HERA uses the mounted key instead whenever that path doesn't exist, so nothing needs
re-entering. The console moves from port `8080` to `8787`.

## Running without Docker

```bash
cd backend
npm install
npm run dev          # tsx watch, or: npm run build && npm start
```

Serve `frontend/index.html` with any static server, or just open the file.

## Configuration

**Providers, appearance, and the system prompt are configured in the UI** and
persisted to `settings.json` in the data directory. Under Docker that directory
is `./data` next to `docker-compose.yml`, so it survives upgrades — and it is *not*
the `backend/data/` folder in your working tree.

These four seed defaults on first run, before any settings file exists:

| Variable | Default | Purpose |
|---|---|---|
| `PORT` | `8787` | Port the backend listens on |
| `HERA_DATA_DIR` | `./data` | Where `settings.json` is written |
| `LOCAL_AI_BASE_URL` | `http://YOUR-OLLAMA-HOST:11434/v1` | Seeds the default local provider |
| `LOCAL_AI_MODEL` | `qwen2.5:14b` | Seeds the default local provider's model |

The Docker setup adds these (all optional outside Docker; `docker-compose.yml` sets them):

| Variable | Set by compose to | Purpose |
|---|---|---|
| `HERA_FRONTEND_DIR` | `/app/frontend` (in the image) | Serve the console at `/` on the backend's port |
| `HERA_SSH_KEY` | `/keys/hera_key` | Key used when a host's saved key path doesn't exist |
| `HERA_KNOWN_HOSTS` | `/data/known_hosts` | Where remembered host keys are kept |
| `HERA_LOCAL_SSH_HOST` | `host.docker.internal` | Read the "local" host over SSH instead of inside the container |
| `HERA_LOCAL_SSH_USER` | `HERA_HOST_USER` from `.env` | User for that SSH login |
| `HERA_LOCAL_SSH_PORT` | (default `22`) | Port for that SSH login |

⚠️ **`.env` files are not loaded.** `dotenv` is listed as a dependency but is
never imported, so these must be set in the real environment — `docker-compose.yml`
does this via `environment:`. Once `settings.json` exists, the seed values are
ignored entirely and the UI is the only source of truth.

## API

| Method | Path | Purpose |
|---|---|---|
| `GET` | `/health` | Liveness probe |
| `GET` | `/status` | Providers (keys omitted) + live health, for the dashboard LEDs |
| `GET` | `/settings` | Full settings, **including provider API keys** |
| `PUT` | `/settings` | Replace settings |
| `POST` | `/providers/test` | Ping one provider — the Settings "Test" button |
| `POST` | `/providers/models` | The models a provider offers this key — the "List models" button |
| `POST` | `/chat` | `{ messages: [...] }` → routed completion |
| `GET`, `POST` | `/conversations` | List or create persistent conversations |
| `GET`, `DELETE` | `/conversations/:id` | Read or delete a conversation |
| `POST` | `/conversations/:id/messages` | Add a message and receive HERA's reply |
| `GET` | `/actions` | List action proposals; optional `?status=pending` |
| `POST` | `/actions/:id/approve` | Approve and execute an allowlisted action |
| `POST` | `/actions/:id/deny` | Deny a pending action |
| `GET`, `PUT` | `/memory` | Read or update `memory/HERA.md` |
| `GET`, `PUT` | `/hosts` | Read or replace host configuration |
| `POST` | `/hosts/test` | Test one SSH host connection |
| `GET` | `/homelab` | Read host state; `?force=1` refreshes it |
| `POST` | `/homelab/refresh` | Force a fresh host scan |

## Architecture

```
Web console  ──►  HERA backend  ──►  AI providers
 (chat, settings,      │             local Ollama / cloud fallback
 homelab, approvals)   ├── SSH host reads
                       └── approved Docker actions
```

The backend is the brain; the web console is its first client. Future episodes
can add integrations such as Proxmox, webhooks, and dashboard synchronization.

## Security notes

This is a **trusted-LAN** service; it is not safe to expose directly to the
internet:

- There is **no authentication** on any endpoint. Anyone who can reach the
  backend can read or modify settings, memory, and hosts, and can approve
  pending actions.
- `GET /settings` returns provider API keys in cleartext to anyone who can reach it.
- CORS is wide open (`cors()` with no options).
- Keys are stored unencrypted in `settings.json`.
- Docker actions are limited to `start`, `stop`, and `restart`, validate the
  host/container, and recheck host policy and container presence at approval.
  This is an application guard, not a substitute for network access controls.

Don't expose port `8787` to the internet, and keep `backend/data/` out of git.

## Roadmap

- **Ep 1** — foundation: console + chat + provider config ✅
- **Ep 2** — HERA sees your homelab (read-only overview) ✅
- **Ep 3** — Docker connector, conversations, memory, approval-gated actions ✅
- **Ep 4** — Proxmox connector (VMs, approval-gated)
- **Ep 5** — webhooks, dashboard sync, proactive alerts
- **Ep 6+** — mobile, voice, and additional integrations

## Safety principles

HERA never performs destructive actions without explicit approval. The AI
decides *what to propose*; connector code executes only *allowed* actions via
official APIs. If HERA is unsure, it asks before proceeding.

## License

MIT — fork it, rebrand it, make it yours.
