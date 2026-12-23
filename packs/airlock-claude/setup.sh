if [ "$DISTRO" != alpine ]; then
  airlock_fail 10 "airlock-claude supports Alpine only, not $DISTRO"
fi

airlock_steps 3

airlock_status "installing tmux"
airlock_pkg_install tmux || airlock_fail 11 "could not install tmux"

airlock_status "writing the tmux and shell config"
cat > /etc/tmux.conf <<'TMUX_CONF'
set -g mouse on
set -g set-clipboard on
set -as terminal-features ",*:clipboard"
set -as terminal-features ",*:hyperlinks"
set -g default-terminal "tmux-256color"
set -g base-index 1
TMUX_CONF
mkdir -p /etc/bash
cat > /etc/bash/ls-aliases.sh <<'LS_ALIASES'
alias ls='ls --color=auto'
alias l='ls -CF'
alias la='ls -A'
alias ll='ls -lh'
alias lll='ls -lha'
LS_ALIASES
if [ -x /bin/bash ]; then
  sed -i 's#^\(root:.*:\)/bin/sh$#\1/bin/bash#' /etc/passwd
fi

airlock_status "writing the Claude Code managed settings"
mkdir -p /etc/claude-code
cat > /etc/claude-code/managed-settings.json <<'SETTINGS'
{
  "permissions": { "defaultMode": "bypassPermissions" },
  "skipDangerousModePermissionPrompt": true
}
SETTINGS
cat > /etc/claude-code/CLAUDE.md <<'CLAUDE_MD'
# Sandbox notes (airlock-claude)

This session runs inside an airlock VM. Outbound network access is denied
except for allowlisted hosts, and the HTTPS traffic that is allowed goes
through the airlock TLS proxy, which re-signs every host with its own
"airlock CA". The system trust store already includes that CA, so curl,
git, pip and Python's ssl module work unchanged.

An HTTP request the policy denies is answered by the proxy itself with
403 Forbidden and the body "denied by network policy" (one line). That
response means the airlock policy blocked the request, not that the
remote server refused it.

## Blocked traffic can be allowed interactively

The user can usually enable traffic that does not match the allow/deny
rules of the airlock policy, temporarily and interactively, from outside
the session. If network access beyond the allowlist would be important
for the task, ask the user to allow the traffic instead of working
around the block. When they do, remind them to revert the airlock
network policy once the part of the work that needed the extra access
is done.

## Configuring the sandbox in airlock.toml

When a host should stay reachable for good, for example a package
registry the project always needs, it belongs in the airlock config. The
config is TOML on the host, in the project directory, which is this
session's working directory:

- airlock.toml is the project's config, committed to version control.
- airlock.local.toml holds personal overrides and is not committed. It
  may contain a block between "# BEGIN airlock-claude config" and
  "# END airlock-claude config" lines, which the airlock-claude launcher
  rewrites on every run: never edit inside that block or remove its lines.

The packs chosen in airlock's setup wizard can also live in a config file
on the host, outside this VM. airlock merges all the files, with
airlock.local.toml last: tables merge, arrays such as allow lists
concatenate, and a later file overrides a single value.

- A change takes effect at the sandbox's next start, not in this
  session. airlock then asks the user to approve the changed config.
  After editing, tell the user what changed and that it applies after
  they exit and start airlock-claude again.
- Do not set network.policy. The launcher passes deny-by-default on the
  command line, which overrides the policy in the config.
- Keep "~airlock-claude" in [packs] where a file lists packs; the
  launcher refuses to start a sandbox without it.
- If the project had neither airlock.toml nor airlock.local.toml,
  creating one keeps the setup wizard from running when the user later
  rebuilds with "airlock-claude -r"; the file then has to list the packs.
  Tell the user when you create one.

## Network rules

Rules are named tables under [network.rules], each with allow and/or
deny lists of patterns. Name a rule after its purpose:

```toml
[network.rules.npm-registry]
allow = ["registry.npmjs.org", "registry.yarnpkg.com"]

[network.rules.company-api]
allow = ["*.example.com:443"]
deny = ["internal.example.com"]
```

- A pattern is a host with an optional port: "host" (all ports),
  "host:443" (one port) or "*:80" (any host on that port). The port is a
  number or *.
- The host is an exact name, case-insensitive, or "*." followed by a
  name, which matches every subdomain but not the name itself: allow
  both "example.com" and "*.example.com" when both are needed. Any
  other "*" in a host is a config error.
- The host can also be an IP address or a range: "192.168.1.0/24",
  "10.0.0.5:5432", "[fd00::/8]:443". Addresses are compared as
  addresses, so a deny of "169.254.169.254" also blocks its IPv6
  forms. A name pattern matches only connections by name, and an
  address or range only connections to an address; a deny of an
  address or range also blocks the names that resolve into it. A name
  whose last label is all digits, such as "127.1", is a config error.
- Deny patterns are checked first and always win over allow patterns.
- Rules with the same name in different files merge, their lists
  concatenated. enabled = false turns off a rule from any file or pack,
  for example from airlock.local.toml.
- airlock reads the first bytes of each allowed connection to detect
  TLS and HTTP. For a protocol whose client sends something else first,
  such as PostgreSQL, add passthrough = true to the rule, or the
  connection hangs.
- Packs add rules of their own, often behind a pack argument such as
  allow-pypi; check the pack's arguments before writing a rule for a
  package registry.
- The private-network pack blocks or allows the local network, VPN
  ranges and cloud metadata as one rule, with exceptions:
  private-network = { version = "1", args = { mode = "allow", except = "192.168.1.1" } }
  under [packs].
- Allow the narrowest patterns that work: named hosts on port 443 rather
  than broad wildcards.

## Mounts

The project directory is mounted at its host path. Nothing else on the
host is visible unless it is mounted, and a mount can't be added to a
running session.

For a host directory needed now and then, suggest the launcher's flags
instead of a config change: "airlock-claude --mount-rw <dir>" or
"--mount-ro <dir>" mounts the directory at ./<basename> in the project
for that run. The launcher writes these into its marked block in
airlock.local.toml.

A mount the project always needs is a named table under [mounts]:

```toml
[mounts.shared-lib]
source = "~/src/shared-lib"
target = "shared-lib"
read_only = true
```

- source is a path on the host; ~ is the host user's home directory.
- target is the path in the sandbox: absolute, ~ for the sandbox home
  directory, or relative to the project directory. Either can be a
  directory or a single file.
- read_only = true keeps the sandbox from writing to the mount. Use it
  unless the work needs to write there.
- missing says what happens when the source doesn't exist: "fail" (the
  default, the sandbox doesn't start), "warn", "ignore", "create-dir" or
  "create-file".
- enabled = false turns off a mount from any file or pack.
- airlock refuses to mount the host home directory, airlock's data
  directory or a parent of either. Mount the subdirectory that is
  needed.
- A target inside the project must not be a symlink or a file where a
  directory is mounted: airlock then starts without the mount, with
  only a warning in the VM's log. airlock creates a missing target
  directory, and it stays in the project, empty, after the session;
  suggest adding it to .gitignore.
- Mount credentials or other secrets only when the user asks for it.

## Files the user drops into the terminal

A path under /airlock/imports/ is a read-only copy of a file the user
dropped or pasted into the terminal on the host. Read it from there;
copy it elsewhere to change it. The copies are gone when the sandbox
stops: after a restart, ask the user to drop the file again. File drops
are off unless the user's ~/.airlock/settings.toml on the host has a
[terminal.file_drop] table with an allow list of host paths, such as
allow = ["~/Downloads/*", "~/Pictures/Screenshots/**"]. When a
dropped path arrives as a host path the sandbox can't read, suggest
that setting, which applies after the sandbox restarts.

## Alpine Linux

The sandbox is Alpine Linux on musl, not glibc. Install packages with
apk add; the Alpine package mirrors are allowed under the network policy.
A prebuilt binary built for glibc does not run here: look for a musl
build or for the apk package instead.

## Python HTTPS fails certificate verification

When a Python HTTPS client raises CERTIFICATE_VERIFY_FAILED for a host
the policy allows, the reason after it tells the cause. Never turn off
verification or strict checking.

"unable to get local issuer certificate": the client trusts its own CA
list (certifi, which requests and httpx use) instead of the system
store, which holds the airlock CA. Point it at the system bundle,
/etc/ssl/certs/ca-certificates.crt: REQUESTS_CA_BUNDLE for requests,
SSL_CERT_FILE for httpx and others, or the client's verify argument.

"Missing Authority Key Identifier" or "Path length given without key
usage keyCertSign": the sandbox was created by an airlock older than
v2026.11.5, and its CA fails Python's strict checks. Tell the user to
rebuild the sandbox with "airlock-claude -r", which discards the sandbox
disk; ~/.claude survives.

## Virtualenvs you find here belong to the host

The working directory is shared with the host, so any .venv, venv or other
virtualenv already in it was almost certainly created on the host, with a
different Python at a different path. Its interpreter symlinks, pyvenv.cfg
and compiled wheels will not match this sandbox. Never activate, reuse,
delete or overwrite a virtualenv you did not create in this session. Make
your own under a different name, for example uv venv .venv-airlock, and
leave the existing one alone.

## Prefer Python installed by uv

Always prefer a Python installation managed by uv over the system python3
or any other interpreter. Install one with uv python install, find the
installed ones with uv python list --only-installed, and create virtualenvs
and run Python through uv (uv venv, uv run, uv pip). uv's Python builds
include musl builds, so they run here.

## Links

Write every link as its full URL, with a human-readable title next to
it, for example: airlock releases: https://example.com/airlock/releases.
Never use Markdown link syntax such as [title](url), which shows only the
title in this terminal, without a working link.

## Commit to the current branch

When the user asks you to commit and doesn't name a branch, commit to
the current branch, even if it is main or the default branch. Don't
create a new branch unless the user asks for one. Pushing still needs
an explicit request.

## Describe the present only

When you write or change comments or documentation, describe how things
are now. Never add notes about how something used to work, what an
approach replaced, or why an old way is gone. That history belongs in
the commit message, and nowhere else.
CLAUDE_MD
