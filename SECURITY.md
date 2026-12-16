# Security Policy

Arrayed holds API keys that can control someone's server. Security reports are taken seriously.

## Supported versions

Arrayed has not been released yet. Until the first release, only the `main` branch is supported. After that, security fixes go into the latest released version.

## Reporting a vulnerability

Please report vulnerabilities **privately** through GitHub's [private vulnerability reporting](https://github.com/miquno/arrayed/security/advisories/new). Do not open a public issue, pull request, or discussion for a vulnerability.

A helpful report contains:

- the affected version or commit,
- a description of the issue and its impact,
- steps to reproduce, ideally with synthetic data or the built-in demo server,
- a suggested fix, if you have one.

**Never include real secrets or server details.** Do not send real API keys, passwords, header values, server addresses, host names, IP addresses, certificate fingerprints, or unredacted logs and screenshots. Replace them with placeholders such as `tower.example` or `192.0.2.10`.

## What to expect

Arrayed is maintained by a single person in their spare time. You can expect:

- an acknowledgment within a week,
- an assessment and, if confirmed, a plan for a fix,
- credit in the advisory and changelog if you want it.

There is no bug bounty.

## Scope

In scope: the Arrayed app and the code in this repository.

Out of scope: vulnerabilities in Unraid OS or the Unraid API itself. Please report those to Lime Technology through their own channels.
