# Unraid API

Arrayed uses only the official Unraid API. It never scrapes the web interface, uses undocumented endpoints, requires SSH or the root password, or asks users to install plugins, scripts, or containers on their server.

Unraid® is a trademark of Lime Technology, Inc. Not affiliated.

## Supported versions

| | Minimum | Notes |
| --- | --- | --- |
| Unraid OS | 7.2 | The API is built into the operating system from 7.2 on. Earlier versions need the Unraid Connect plugin, which Arrayed does not ask users to install. |
| Unraid API | to be set | The minimum API version is defined together with the connection test and capability detection. The queries in this repository were checked against the schema at tag `v4.37.14` (last schema change in commit `3371fd43a354259aa2527f006d1f3d561fa3923a`). |

## Endpoint and authentication

- GraphQL over HTTP: `POST <server>/graphql`, on the same host as the web interface. A path prefix is supported for reverse proxies.
- Authentication: an API key in the `x-api-key` header. Arrayed uses API keys only; it does not use web interface sessions or cookies.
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
| Array, disks, parity status | `ARRAY:READ_ANY` | No |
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
| `DashboardQuery` | `info { os cpu }`, `metrics { cpu memory }` | `info.os.uptime` is the boot time, not a duration. |
| `ArrayStatusQuery` | `array` | Disk sizes arrive in KiB and file system sizes in KB; both are converted to bytes. A disk's `id` contains its serial number. The separate `disks` query is not used, because it inspects the disk hardware. |
| `ContainersQuery` | `docker { containers }` | `isUpdateAvailable` is behind a server feature flag and therefore not requested. API 4.25.3 reports paused containers as `EXITED`. |
| `VirtualMachinesQuery` | `vms { domains }` | The server answers with an error while its VM service is off. |
| `NotificationsQuery` | `notifications { overview list }` | The latest 100 of one folder (unread or archive). |

`BigInt` values arrive as JSON numbers, or as strings when they are too large for JavaScript. Both are accepted.

## Compatibility at runtime

- `ServerVersionsQuery` reads `info { versions { core { unraid api } } }` to identify the Unraid OS and API versions.
- Capabilities are detected, not assumed: a missing permission (`FORBIDDEN`) disables the feature with an explanation; missing or unknown fields decode as absent or `.unknown` instead of failing the whole screen.
- When a server is older than the minimum, Arrayed shows a clear message. It never falls back to undocumented endpoints.

## Sources

- Unraid API overview: <https://docs.unraid.net/API/>
- Using the API (endpoint, header, roles): <https://docs.unraid.net/API/how-to-use-the-api/>
- CLI reference (API keys, developer mode): <https://docs.unraid.net/API/cli/>
- Unraid API repository and published schema: <https://github.com/unraid/api>
- Third-party app naming and trademark policy: <https://unraid.net/policies>
