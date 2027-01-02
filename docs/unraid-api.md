# Unraid API

Arrayed uses only the official Unraid API. It never scrapes the web interface, uses undocumented endpoints, requires SSH or the root password, or asks users to install plugins, scripts, or containers on their server.

Unraid® is a trademark of Lime Technology, Inc. Not affiliated.

## Supported versions

| | Minimum | Notes |
| --- | --- | --- |
| Unraid OS | 7.2 | The API is built into the operating system from 7.2 on. Earlier versions need the Unraid Connect plugin, which Arrayed does not ask users to install. |
| Unraid API | 4.25.3 | The version that ships with Unraid 7.2.0. The queries in this repository were checked against the schemas at tags `v4.25.3` and `v4.37.14`. |

## Endpoint and authentication

- GraphQL over HTTP: `POST <server>/graphql`, on the same host as the web interface. A path prefix is supported for reverse proxies.
- Authentication: an API key in the `x-api-key` header. Arrayed uses API keys only; it does not use web interface sessions or cookies.
- Custom headers for a reverse proxy in front of the server (for example Cloudflare Access) are sent with every request, only to the configured address.
- Keys are created by the server owner under *Settings → Management Access → API Keys*, or with `unraid-api apikey --create` on the server.

## Permission model

An API key has roles and per-resource permissions:

- Roles: `ADMIN` (everything), `VIEWER` (read-only access to all resources), `GUEST` (own profile only), and the internal `CONNECT` role.
- Permissions: a resource (for example `DOCKER`, `ARRAY`, `VMS`, `NOTIFICATIONS`, `INFO`) with actions `CREATE`, `READ`, `UPDATE`, `DELETE`, each as `_ANY` or `_OWN`.

Arrayed recommends the smallest key that covers the features a user wants. A `VIEWER` key is enough for monitoring. Arrayed never creates, widens, or rotates keys on the server.

### Permissions per planned feature

Planned values; each feature issue confirms them against the schema and a test server before the feature ships.

| Feature | Minimum permissions | Changes server state |
| --- | --- | --- |
| Connection test, version and capability detection | `INFO:READ_ANY` | No |
| Dashboard (system metrics) | `INFO:READ_ANY` | No |
| Array, disks, parity status and history | `ARRAY:READ_ANY` | No |
| Docker containers (list, detail) | `DOCKER:READ_ANY` | No |
| Docker start, stop, restart | `DOCKER:UPDATE_ANY` | Yes, with confirmation |
| Notifications (list) | `NOTIFICATIONS:READ_ANY` | No |
| Notifications (archive) | `NOTIFICATIONS:UPDATE_ANY` | Yes, explicit action |
| VMs (list) | `VMS:READ_ANY` | No |
| VM actions | `VMS:UPDATE_ANY` | Yes, with confirmation |

## Schema handling

- The server blocks GraphQL introspection unless developer mode is enabled, so Arrayed cannot read the schema at runtime.
- The schema is published as `api/generated-schema.graphql` in the Unraid API repository. Arrayed does not commit a copy (the repository is licensed differently); queries are written by hand as `QueryOperation` and `MutationOperation` types, and this document records the schema version they were checked against.
- The server limits query cost, depth (20), aliases (100), and tokens. Arrayed's queries are small and named.
- The API applies rate limiting. `HTTP 429` maps to `UnraidAPIError.rateLimited`; Arrayed does not retry automatically.

## Queries

Checked against the published schemas at `v4.25.3` and `v4.37.14`.

| Query | Reads | Notes |
| --- | --- | --- |
| `SystemQuery` | `info { os cpu }` | Asked every five minutes, because the server starts several programs for each answer. `info.os.uptime` is the boot time, not a duration. |
| `SystemLoadQuery` | `metrics { cpu memory }` | Asked every five seconds while the dashboard is on screen, because it costs the server little. |
| `ArrayStatusQuery` | `array` | Disk sizes arrive in KiB and file system sizes in KB; both are converted to bytes. A disk's `id` contains its serial number. `warning` and `critical` are limits for the used space in percent, not for the temperature; the API does not report the temperature limits. `parityCheckStatus` has an `errors` field, but the server never fills it. The separate `disks` query is not used, because it inspects the disk hardware. |
| `ParityHistoryQuery` | `parityHistory` | The date is the end of a check. The speed is a number of bytes per second, or text such as `183.6 MB/s` from older Unraid versions. Rebuilds are listed too. Without a history file the server answers with an error, and an empty file gives one failed check without a date, which the app leaves out. |
| `ContainerWebInterfaceQuery` | `docker { container { webUiUrl } }` | Since API 4.29.0, so it is a query of its own. The server puts its address in the local network into the template's text. Only `http` and `https` addresses without a user name are used. |
| `ContainersQuery` | `docker { containers }` | `isUpdateAvailable` is behind a server feature flag and therefore not requested. API 4.25.3 reports paused containers as `EXITED`. A failing health check is only part of the `status` text. The server answers with an error while Docker is off. |
| `VirtualMachinesQuery` | `vms { domains }` | The server answers with an error while its VM service is off. |
| `UnreadCountQuery` | `notifications { overview }` | Asked every minute for the dot on the bell. The server has the number ready, while it reads a file for each notification of `NotificationsQuery`. |
| `NotificationsQuery` | `notifications { overview list }` | The latest 100 of one folder (unread or archive). |

`BigInt` values arrive as JSON numbers, or as strings when they are too large for JavaScript. Both are accepted.

## Compatibility at runtime

- `ServerVersionsQuery` reads `info { versions { core { unraid api } } }` to identify the Unraid OS and API versions.
- Capabilities are detected, not assumed: a missing permission (`FORBIDDEN`) disables the feature with an explanation; missing or unknown fields decode as absent or `.unknown` instead of failing the whole screen.
- `ConnectionTest` checks a server before it is saved. It reads the versions first and stops if the server is unreachable, rejects the key, or is too old. A prerelease of a minimum version counts as older than that version.
- It then probes read access to `array`, `docker`, `notifications`, and `vms` with one small query each. The versions query itself proves `INFO:READ_ANY`. Each feature is reported as allowed, denied, or undetermined (the probe failed for another reason).
- The probes cover read access only. They do not test `UPDATE_ANY`, because only a change to the server could prove it, and they do not test `DISK:READ_ANY`, because the `disks` query makes the server inspect its disk hardware.
- When a server is older than the minimum, Arrayed shows a clear message. It never falls back to undocumented endpoints.

## Sources

- Unraid API overview: <https://docs.unraid.net/API/>
- Using the API (endpoint, header, roles): <https://docs.unraid.net/API/how-to-use-the-api/>
- CLI reference (API keys, developer mode): <https://docs.unraid.net/API/cli/>
- Unraid API repository and published schema: <https://github.com/unraid/api>
- Third-party app naming and trademark policy: <https://unraid.net/policies>
