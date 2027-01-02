# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## Unreleased

### Added

- Project structure, contribution and security guidelines, and continuous integration.
- `UnraidAPI` package: transport, typed queries, confirmed mutations, and response limits.
- Offline demo server with synthetic data.
- Connection test in the API client: checks reachability, the API key, the Unraid and API versions, and which features the key can read. Requires Unraid 7.2.0 with API 4.25.3 or later.
- TLS policy in the API client: self-signed certificates can be pinned per server by their SHA-256 fingerprint, and a changed certificate blocks the connection. Self-signed certificates and plain HTTP work only on the local network.
- Storage for server profiles, API keys, and custom reverse proxy headers, only in the Keychain of the device and never synced. Removing a server deletes all of its data, and servers left over from an earlier installation are deleted when the app is first opened.
- Read-only queries for the dashboard, array and disks, Docker containers, virtual machines, and notifications, with synthetic demo data for each: a healthy server, an empty one, and one with problems and unusual data.
- App shell: start screen, tabs for dashboard, array, Docker, and VMs with a sidebar on iPad, a server list, and an entry to demo mode.
- Adding, changing, and removing servers: a form with a connection test, a guide for creating a read-only API key, custom reverse proxy headers, and help for every failed test. Self-signed certificates and plain HTTP are off by default, come with a warning, and can be allowed only for addresses on the local network. A self-signed certificate is trusted only after its fingerprint was confirmed. iOS does not offer to save API keys as passwords.
- Dashboard: load of the processor and its threads, memory, state of the array with disks that need attention, started containers and VMs, uptime, and versions. It updates every few seconds while it is on screen.
- Array section: state of the array, progress or result of the parity check, and all disks with temperature, used space, and problems. Sleeping disks are not woken up.
- Docker section: all containers by name, with their state and port. Containers whose health check fails are also named on the dashboard.
- VMs section: all virtual machines by name, with their state. Crashed ones are also named on the dashboard.
- Several servers: the list shows which of them answer, and the one that was open last opens again at the next launch.
- German translation.
- App icon.
- Page for each container with its ports, image, and state, and buttons to start, restart, and stop it. Every action has to be confirmed, runs once, and needs an API key with `DOCKER:UPDATE_ANY`. Restarting needs API 4.36.0 or later.
- Link from a running container to its web interface, which opens in the browser. Needs API 4.29.0 or later.
- Page for each VM with buttons to start, pause, resume, restart, and shut it down, and to stop it by force if it no longer responds. Every action has to be confirmed, runs once, and needs an API key with `VMS:UPDATE_ANY`.
- Notifications, unread or archived. Swipe to archive one or to mark it as unread, or archive all of them after a confirmation. The bell shows when something is unread. Archiving needs an API key with `NOTIFICATIONS:UPDATE_ANY`.
- Page for each disk with its state, space, and type, and a page with the running parity check and the earlier ones with their duration, speed, and errors.
- App lock with Face ID, Touch ID, or the device passcode. Arrayed locks as soon as you leave it, and the app switcher shows nothing. The switch is in the list of servers.
- With several servers, one of them can open at every launch instead of the last one.
- Page about the app with its version, the privacy policy, and the source code.
- Privacy policy, and the texts for the App Store.
