# airlock-claude

Run Claude Code sandboxed in
[airlock](https://github.com/milankinen/airlock), in any directory, on top
of airlock's own packs and templates plus one user pack of its own. The
script starts the project's sandbox with network access denied by default
and drops you into a Claude Code session inside tmux.

## Prerequisites

- [`airlock`](https://github.com/milankinen/airlock) v2026.10.5 or newer
  (user packs).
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

## Shell completion

`completions/` holds tab completion for `airlock-claude` and for
`airlock` itself, which ships none of its own:

| | bash | zsh |
|---|---|---|
| `airlock-claude` | `airlock-claude.bash` | `_airlock-claude` |
| `airlock` | `airlock.bash` | `_airlock` |

The `airlock-claude` completion covers the flags, directories after
`--mount-rw` and `--mount-ro`, file names after `--`, and, with `-x`, the
command after `--` and its own arguments. The `airlock` completion covers
its commands and their aliases (`airlock sel<TAB>` gives `self-update`),
the subcommands of `network`, `secrets`, `sandboxes` and `templates`, each
command's options and the values of `--network`, `--log-level`,
`--format` and `--mode`, the command line of `exec`, `acp` and
`start -- …`, and the sandbox ids, template names and secret names that
`airlock sandboxes list`, `airlock templates list` and
`airlock secrets list` print. It matches the commands of airlock
v2026.11.1; a command or option a later release adds doesn't complete until
the files are updated.

The commands below link to the checkout, so a `git pull` updates the
completions too. Open a new shell afterwards.

### bash, for your user

With the [bash-completion](https://github.com/scop/bash-completion)
package (2.x), which loads a completion the first time its command is
completed, link each file under its command's name:

```sh
mkdir -p ~/.local/share/bash-completion/completions
ln -s ~/src/airlock-claude/completions/airlock-claude.bash \
  ~/.local/share/bash-completion/completions/airlock-claude
ln -s ~/src/airlock-claude/completions/airlock.bash \
  ~/.local/share/bash-completion/completions/airlock
```

Without bash-completion, source the files from `~/.bashrc`:

```sh
source ~/src/airlock-claude/completions/airlock-claude.bash
source ~/src/airlock-claude/completions/airlock.bash
```

Completing a command line inside the sandbox (after `airlock-claude -x
--`, `airlock exec`, `airlock acp` or `airlock start --`) with that
command's own completion needs bash-completion; without it, the first
word completes as a command name and the rest as file names.

### bash, for every user

Put each file under its command's name in bash-completion's system
directory: `/usr/local/share/bash-completion/completions` on Linux,
`$(brew --prefix)/share/bash-completion/completions` with Homebrew.

```sh
sudo install -m 644 ~/src/airlock-claude/completions/airlock-claude.bash \
  /usr/local/share/bash-completion/completions/airlock-claude
sudo install -m 644 ~/src/airlock-claude/completions/airlock.bash \
  /usr/local/share/bash-completion/completions/airlock
```

### zsh, for your user

Add the directory to `fpath` in `~/.zshrc`, before `compinit` runs (with
Oh My Zsh or another framework that runs `compinit`, before the framework
is loaded):

```sh
fpath=(~/src/airlock-claude/completions $fpath)
autoload -Uz compinit && compinit
```

If the completions don't show up, `compinit`'s cache is stale: run
`rm -f ~/.zcompdump*` and open a new shell.

### zsh, for every user

Put `_airlock-claude` and `_airlock` in a directory on zsh's default
`fpath`: `/usr/local/share/zsh/site-functions` on most Linux builds,
`$(brew --prefix)/share/zsh/site-functions` with Homebrew.

```sh
sudo install -m 644 ~/src/airlock-claude/completions/_airlock-claude \
  ~/src/airlock-claude/completions/_airlock \
  /usr/local/share/zsh/site-functions/
```

The system-level commands copy the files rather than link them, so the
completions don't depend on another user's home directory; repeat the
copy after an update that changes them.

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
- `-c`, `--remote-control` — make `/remote-control` work in this sandbox
  (see **Remote Control** below).
- `-x`, `--exec` — run the command after `--` in place of `claude`.
- `-r`, `--rebuild` — remove the project's sandbox (`airlock remove`) and
  start again, so airlock makes a fresh one and the wizard runs again.
  Anything installed inside the VM is lost; your persisted Claude settings
  and login are not, except a `-c` login, which lives in the sandbox.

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
empty, after the session, and a same-named project directory is
shadowed for the session, untouched underneath.

**Remote Control.** airlock's `anthropic` network service, which keeps
the real tokens on the host, refuses the credential Claude Code's
`/remote-control` connects with
([airlock#23](https://github.com/milankinen/airlock/issues/23)). `-c`
turns the service off for the run, allows `platform.claude.com` for
`/login`, and gives the sandbox a Claude Code directory of its own, in
the sandbox directory, in place of the `~/.claude` the `claude` pack
shares between sandboxes; it also clears the pack's
`CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC`, which hides the command. The
settings go into the same marked block of `airlock.local.toml` as the
mounts. Run `/login` once in the first `-c` session: the sign-in is the
manual one (open the printed URL, paste the code back), and the real
tokens land in that directory, seen by this sandbox only. The directory
starts empty, so settings from the shared one don't carry over, and
`airlock remove` (or `-r`) deletes it. Switching `-c` on or off is a
configuration change that `airlock` asks about at start, and like the
mounts, `-c` needs the sandbox to exist already.

**Session log.** Every run records the session's raw terminal stream to
`pty.dump` in the sandbox directory (`airlock info` shows it; one previous
run is kept as `pty.dump.previous`), and when `airlock` exits the last
lines are reprinted, escape-stripped — the monitor and tmux restore the
host screen on exit and would otherwise take a crash's final words with
them. The tail goes to stderr, so `-p` output on stdout stays clean.

**Python HTTPS.** Allowed HTTPS traffic is re-signed by `airlock`'s TLS
proxy, and Python 3.13+ strict certificate checking rejects its
certificates (`Missing Authority Key Identifier`); `curl`, `git` and `pip`
are fine. The managed `/etc/claude-code/CLAUDE.md` already tells every
session the per-client workaround, how to recognise a network-policy
denial, that packages come from `apk`, to prefer Python installed by `uv`,
and to leave host-made virtualenvs alone.

Apart from that marked block and the pack it copies into
`~/.airlock/packs`, the script writes no config. The wizard's
answers live in the sandbox directory, and `airlock remove` deletes them
with it; a project's own `airlock.toml` applies as usual.

For how each step works and why it's shaped the way it is, see
[AGENTS.md](AGENTS.md).
