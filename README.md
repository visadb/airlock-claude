# airlock-claude

Run Claude Code sandboxed in
[airlock](https://github.com/milankinen/airlock), in any directory, on top
of airlock's own packs and templates plus one user pack of its own. The
script starts the project's sandbox with network access denied by default
and drops you into a Claude Code session inside tmux.

## Prerequisites

- [`airlock`](https://github.com/milankinen/airlock) v2026.12.2 or newer
  (user packs, TLS certificates that pass Python's strict checks, IP
  address network rules and file drops).
- Nothing else: no container engine, no image build. The sandbox is
  airlock's `alpine` and `claude` packs plus this repository's
  `airlock-claude` pack, or a template built from them.

## Install

Clone this repository and put a symlink to its `airlock-claude` on your
`PATH`, for example:

```sh
ln -s ~/src/airlock-claude/airlock-claude ~/.local/bin/airlock-claude
```

Run from the checkout (directly or through such a symlink), the script
copies `packs/airlock-claude` to `~/.airlock/packs/airlock-claude` on every
run, updating the copy when the checkout's pack has changed. airlock
doesn't follow a symlinked pack, so it has to be a copy. A copy of the
script outside a checkout needs that installed pack and stops if it is
missing. If you set `packs.dirs` in `~/.airlock/settings.toml`, keep
`~/.airlock/packs` in it.

## Usage

From any directory you want to work in:

```sh
airlock-claude
```

**First run in a project.** airlock's setup wizard appears. Select
`alpine` as the base image, `claude` under coding agents and
`airlock-claude (local)`, or select a template built with them, then
`start`. airlock installs the packs onto the sandbox disk (a minute or two)
and the session begins. Later runs skip the wizard. The wizard needs a
terminal, so run a project's first session interactively before scripting
`-p` runs in it. A sandbox set up without the `airlock-claude` pack is
refused at launch, with a pointer to `-r`. In a project whose own
`airlock.toml` keeps the wizard away, add `"~airlock-claude" = {}` under
`[packs]` in `airlock.local.toml` instead.

**Templates.** `airlock templates create <name>` runs the same wizard
once and keeps the result; a sandbox made from the template starts at
once, with nothing to install. The wizard lists your templates at the top.

The session runs in bypass-permissions mode — the VM is the sandbox, so
permission prompts aren't what's keeping it contained — with network
access denied by default: the Claude API and sign-in hosts (from the
`claude` pack), the Alpine package mirrors (from the `alpine` pack) and
whatever rules your project's `airlock.toml` adds are reachable, nothing
else.

Anything after `--` is passed to `claude` unchanged; with `-x`, it
*replaces* `claude` as the command run in the VM:

```sh
airlock-claude -- --resume
airlock-claude -M -- -p "run the tests and fix failures"
airlock-claude -x -- bash               # a sandboxed shell, no claude
```

### Flags

- `-T`, `--no-tmux` — run `claude` directly instead of inside tmux.
- `-M`, `--no-monitor` — skip `airlock`'s monitor TUI, which shows the
  network policy at work.
- `--mount-rw <dir>`, `--mount-ro <dir>` — bring other host directories
  into the sandbox, read-write or read-only (repeatable; see **Mounts**
  below).
- `-x`, `--exec` — run the command after `--` in place of `claude`.
- `-r`, `--rebuild` — remove the project's sandbox (`airlock rm`) and
  start again, so airlock makes a fresh one and the wizard runs again.
  Anything installed inside the VM is lost; your persisted Claude settings
  and login are not.

## Things to know

**The airlock-claude pack.** When airlock installs the sandbox, the pack
installs tmux, writes `/etc/tmux.conf` (mouse on, copies go to the host
clipboard, windows numbered from 1), makes `bash` root's login shell, so
new tmux windows open bash, writes `/etc/bash/ls-aliases.sh` (coloured
`ls` and `l`, `la`, `ll`, `lll`), and writes Claude Code's managed settings
(bypass permissions) and managed `CLAUDE.md` under `/etc/claude-code`. It
supports Alpine only. When the pack changes, for example after a
`git pull`, the next start asks once what to do with the sandbox:
"Reinstall on top" brings the change in and keeps everything else.

**tmux.** The session runs inside tmux, so you can split a pane and have a
shell next to Claude Code without leaving the sandbox. Detaching
(`prefix+d`) doesn't leave a session to come back to — the tmux client is
what `airlock` waits on, so detaching stops the VM.

**Login.** Your host `~/.claude` stays on the host; the `claude` pack mounts
its own, shared by every sandbox with the pack. Run `/login` in the
session: the sign-in page opens in your host browser, the real tokens stay
on the host, and the session only ever sees surrogates. A
`CLAUDE_CODE_OAUTH_TOKEN` or `ANTHROPIC_API_KEY` on the host (or in
`airlock`'s vault) is used the same way.

**Network.** The script passes `--network deny-by-default` on every run.
That overrides the policy in your `airlock.toml` for the run; the rules in
it still apply. Allow more by adding rules there, or temporarily from the
monitor.

**Mounts.** Each `--mount-rw`/`--mount-ro` directory appears in the VM
under the project directory, named after its basename (two mounts can't
share one). The mounts are written as one marked block in the project's
`airlock.local.toml` — created if missing, the block replaced on every
run and removed on a run without mount flags, anything else in the file
left alone — so add `airlock.local.toml` to the project's `.gitignore`.
The block is bounded by `# BEGIN airlock-claude config` and
`# END airlock-claude config` lines; don't edit inside it, and keep both
lines, since a block missing its END line stops the script.
A changed mount set is a configuration change: `airlock` asks about it
once at start; accept it. Without a terminal that question aborts, so
change mounts in an interactive run first. Mounts need a sandbox to
exist already: on a project's first run, or together with `-r`, they are
refused, because the file would keep the setup wizard from appearing; run
once without them.
The mount point `airlock` creates in the project directory remains,
empty, after the session. A same-named project directory is shadowed
for the session, untouched underneath; a same-named symlink or file in
the project is refused.

**Session log.** Every run records the session's raw terminal stream to
`pty.dump` in the sandbox directory (`airlock info` shows it; one previous
run is kept as `pty.dump.previous`), and when `airlock` exits the last
lines are reprinted, escape-stripped — the monitor and tmux restore the
host screen on exit and would otherwise take a crash's final words with
them. The tail goes to stderr, so `-p` output on stdout stays clean.

**Dropping files.** `airlock` can copy a file you drag or paste into the
terminal, a screenshot for instance, into the sandbox, read-only under
`/airlock/imports`, and hand Claude Code that path instead of the host
path. It is off until `~/.airlock/settings.toml` on the host lists the
files it may copy:

```toml
[terminal.file_drop]
allow = ["~/Downloads/*", "~/Pictures/Screenshots/**"]
```

The setting applies from the sandbox's next start, and the copies go
away when it stops. See airlock's
[File attachments](https://github.com/milankinen/airlock/blob/main/docs/manual/src/usage/file-attachments.md).

**Python HTTPS.** Allowed HTTPS traffic is re-signed by `airlock`'s TLS
proxy. In a sandbox made by `airlock` v2026.11.5 or newer, its
certificates pass Python 3.13+'s strict checks. A sandbox made earlier
keeps its older CA, and Python HTTPS fails there with
`CERTIFICATE_VERIFY_FAILED` until the sandbox is rebuilt with `-r`.
`requests` and `httpx` trust their own CA list (certifi) unless pointed
at the system bundle. The managed `/etc/claude-code/CLAUDE.md` tells
every session how to tell these apart and fix each without turning the
checks off, how to recognise a network-policy denial, how to add
network rules (host names, IP addresses and ranges) and mounts to
`airlock.toml`, where files you drop into the terminal land, that packages come from `apk`, to prefer Python installed by `uv`, to leave
host-made virtualenvs alone, to write links as full URLs with a title
beside them, and to commit to the current branch, main
included, when you ask for a commit without naming a branch.

Apart from the mounts block and the pack it copies into
`~/.airlock/packs`, the script writes no config. The wizard's
answers live in the sandbox directory, and `airlock rm` deletes them
with it; a project's own `airlock.toml` applies as usual.

For how each step works and why it's shaped the way it is, see
[AGENTS.md](AGENTS.md).

## Shell completion

`completions/` holds tab completion for `airlock-claude`. For `airlock`
itself, run `airlock completions install`.

**bash**

With the [bash-completion](https://github.com/scop/bash-completion)
package (2.x), which loads a completion the first time its command is
completed, link the file under its command's name:

```sh
mkdir -p ~/.local/share/bash-completion/completions
ln -s ~/src/airlock-claude/completions/airlock-claude.bash \
  ~/.local/share/bash-completion/completions/airlock-claude
```

**zsh**

Add the directory to `fpath` in `~/.zshrc`, before `compinit` runs (with
Oh My Zsh or another framework that runs `compinit`, before the framework
is loaded):

```sh
fpath=(~/src/airlock-claude/completions $fpath)
autoload -Uz compinit && compinit
```

If the completions don't show up, `compinit`'s cache is stale: run
`rm -f ~/.zcompdump*` and open a new shell.
