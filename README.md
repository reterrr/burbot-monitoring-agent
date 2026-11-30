# Burbot Monitoring Agent

This repository owns the Firefox WebExtension code that claims Burbot
monitoring jobs, opens isolated monitoring tabs, evaluates pinned SelectorTrees
and uploads rendered DOM evidence and archives. The Docker headless image runs the
job worker. The interactive extension uses the shared selector and archive
primitives for editing and replay.

## Build and test

```sh
npm ci
npm run typecheck
npm test
npm run build
docker build -f docker/Dockerfile -t burbot-monitoring-agent:dev .
```

`dist/monitoring-agent.xpi` is the monitoring-only add-on. The image uses Mozilla
Firefox Developer Edition 162.0b3 for Linux x86-64. The Dockerfile verifies the
archive SHA-256, and the image disables Firefox's app updater. Update the version
and checksum together and rerun the browser integration when upgrading Firefox.
Builds behind a private TLS proxy can pass a CA bundle with the BuildKit secret
`--secret id=build_ca,src=/path/to/ca-bundle.pem`.

The original desktop extension was tested before extraction in native headless
162.0b3. A real fixture served through Firefox produced evaluated,
JavaScript-rendered evidence and a CSS archive. The test exercised runtime
startup, storage, alarms, isolated tabs and sessions, DNS, script injection and
WebRequest response filtering after granting the desktop add-on's optional
permissions. Firefox removed the tab and contextual identity after the job.

## Container configuration

Register the worker as an operator through Burbot's
`POST /monitoring/agents/register` endpoint with
`"capabilities": ["monitoring.jobs"]`. Use the issued token in the worker.
Strict mode also requires the backend agent's Source assignments and approved
HTTPS website origins. Existing agent tokens retain job access after the
capability migration. The separate `snapshot.open` role is for a desktop viewer.

| Environment variable | Value |
| --- | --- |
| `BURBOT_API_ORIGIN` | Browser-visible Burbot API origin |
| `BURBOT_STORAGE_ORIGIN` | Browser-visible origin used for MinIO presigned uploads |
| `BURBOT_MONITORING_AGENT_TOKEN` | Issued `monitoring.jobs` token |
| `BURBOT_MONITORING_AGENT_TOKEN_FILE` | Mounted token file as an alternative to the token environment variable |
| `BURBOT_MONITORING_AGENT_MODE` | `strict` by default. Use `trusted` for a backend configured and enrolled in trusted mode |
| `BURBOT_MONITORING_ALLOWED_ORIGINS` | Comma-separated approved HTTPS origins for strict mode |
| `BURBOT_MONITORING_ENABLED` | `true` by default. Set `false` to pause the agent |
| `BURBOT_TLS_CA_FILE` | Optional mounted PEM CA certificate for the Firefox profile |

API and storage accept HTTPS or loopback HTTP. The storage origin must match the
origin Burbot signs in `MONITORING_S3_PUBLIC_URL`. Source URLs pass their own
origin, DNS and redirect checks. On a Docker bridge, connect to HTTPS endpoints
or proxy the API and S3 services over HTTPS. For local Linux loopback endpoints,
use Burbot's host-network Compose override.

Set `BURBOT_MONITORING_SNAPSHOT_MODE=minimal` or `full` on the backend. The
backend includes the policy and limits when the agent claims a job. Full mode
uses Burbot's content-addressed MinIO uploads and reports missing or truncated
resources separately from canonical evidence.

## Lifecycle and isolation

The entrypoint writes Firefox managed storage with mode `0600` and installs the
image's XPI in the dedicated profile on startup. Developer Edition allows this
local unsigned XPI with the preference scoped to that profile. Firefox runs
directly in native headless mode as UID `10001`. Recreating the container applies
new configuration or an updated image. Preserve `/var/lib/burbot/profile` to
keep the agent's pending completion outbox and staged archive resources. Burbot
expires and retries interrupted leases.

The Compose service drops capabilities and has no published ports. The Firefox
profile belongs to a single worker. Containerized Firefox may lack nested user
namespaces under Docker's default seccomp profile. Use the dedicated bridge
and host egress controls when the worker needs network isolation beyond the
WebExtension's request checks.

## Update the consumers

```sh
git clone --recurse-submodules https://github.com/reterrr/extension.git
git clone --recurse-submodules https://github.com/reterrr/burbot.git
git submodule update --init --recursive
```

The consumers pin this repository at `packages/monitoring-agent`. To release a
change, test and commit it here, then check out that commit in each submodule
and commit each consumer's gitlink. The desktop extension bundles the shared
utilities and keeps its viewer settings and replay in its own entry point.
The SelectorTree resolver, portable types, validation, and ordering live here
because capture and desktop editing use the same definitions and runtime.

Run the disposable PostgreSQL/MinIO browser integration from the Burbot
checkout. It covers both backend snapshot policies, lease recovery and blocked
navigation. Its desktop option verifies role separation and replays a headless
archive. [Burbot monitoring guide](https://github.com/reterrr/burbot/blob/main/docs/monitoring.md)
