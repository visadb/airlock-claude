_airlock_canonical() {
  local group=$1 word=$2
  case $group:$word in
    :rm) echo remove ;;
    :x) echo exec ;;
    :show) echo info ;;
    :secret) echo secrets ;;
    :sandbox) echo sandboxes ;;
    :template) echo templates ;;
    ?*:ls) echo list ;;
    ?*:rm) echo remove ;;
    *) echo "$word" ;;
  esac
}

_airlock_subcommands() {
  local group=$1
  case $group in
    '') echo "start remove rm exec x acp info show config network secrets secret sandboxes sandbox templates template self-update help" ;;
    network) echo "forward help" ;;
    secrets) echo "list ls add remove rm help" ;;
    sandboxes) echo "list ls info config remove rm help" ;;
    templates) echo "list ls info create remove rm help" ;;
  esac
}

_airlock_options() {
  local cmd=$1 sub=$2
  case $cmd:$sub in
    :) echo "-q --quiet -V --version" ;;
    start:) echo "--log-level --sandbox-cwd -l --login -v --verbose -m --monitor --network -y --yes --allow-configuration-changes --auto-approve-packs" ;;
    remove:) echo "-f --force" ;;
    exec:) echo "-w --cwd -e --env -l --login --follow-git-worktree" ;;
    acp:) echo "--log-level --pass-client-capabilities --follow-git-worktree --proxy-mcp-servers -e --env -l --login" ;;
    info:) echo "--json" ;;
    config:) echo "--resolved --format" ;;
    self-update:) echo "--check" ;;
    network:forward) echo "--mode --follow-git-worktree" ;;
    secrets:add) echo "--stdin -y --yes" ;;
    sandboxes:info) echo "--json" ;;
    sandboxes:config) echo "--resolved --format" ;;
    sandboxes:remove) echo "-f --force" ;;
    templates:create) echo "-f --force --log-level -v --verbose" ;;
    templates:remove) echo "-f --force" ;;
  esac
  echo "-h --help"
}

_airlock_takes_value() {
  case $1 in
    --log-level|--sandbox-cwd|--network|-w|--cwd|-e|--env|--format|--mode) return 0 ;;
  esac
  return 1
}

_airlock_values() {
  local option=$1
  case $option in
    --log-level) echo "trace debug info warn error" ;;
    --network) echo "allow-always deny-always allow-by-default deny-by-default" ;;
    --format) echo "toml json yaml" ;;
    --mode) echo "guest host" ;;
  esac
}

_airlock_listed_names() {
  local group=$1
  airlock "$group" list </dev/null 2>/dev/null | tail -n +2 | while IFS=$' \t' read -r name _; do
    printf '%s\n' "$name"
  done
}

_airlock() {
  local cur=${COMP_WORDS[COMP_CWORD]} prev=${COMP_WORDS[COMP_CWORD-1]}
  local i word cmd= sub= positionals=0 command_line=0 double_dash=0
  COMPREPLY=()
  for (( i = 1; i < COMP_CWORD; i++ )); do
    word=${COMP_WORDS[i]}
    if [[ $word == -- ]]; then
      double_dash=$i
      break
    fi
    if [[ $word == -* ]]; then
      if _airlock_takes_value "$word"; then
        (( i++ ))
        [[ ${COMP_WORDS[i]} == = ]] && (( i++ ))
      fi
      continue
    fi
    if [[ -z $cmd ]]; then
      cmd=$(_airlock_canonical "" "$word")
    elif [[ -z $sub && -n $(_airlock_subcommands "$cmd") ]]; then
      sub=$(_airlock_canonical "$cmd" "$word")
    else
      (( positionals++ ))
      if [[ $cmd == exec || $cmd == acp ]]; then
        command_line=$i
        break
      fi
    fi
  done

  if (( command_line == 0 && double_dash > 0 )) && [[ $cmd == start || ( $cmd == acp && $positionals == 0 ) ]]; then
    command_line=$(( double_dash + 1 ))
  fi
  if (( command_line > 0 )); then
    if type _command_offset >/dev/null 2>&1; then
      _command_offset "$command_line"
      return 0
    fi
    local IFS=$'\n'
    if (( COMP_CWORD == command_line )); then
      COMPREPLY=($(compgen -c -- "$cur"))
    else
      compopt -o filenames 2>/dev/null
      COMPREPLY=($(compgen -f -- "$cur"))
    fi
    return 0
  fi
  (( double_dash > 0 )) && return 0

  local IFS=$'\n'
  if [[ $cur == = ]] && _airlock_takes_value "$prev"; then
    cur=
  elif [[ $prev == = ]] && (( COMP_CWORD >= 2 )); then
    prev=${COMP_WORDS[COMP_CWORD-2]}
  fi
  if _airlock_takes_value "$prev"; then
    COMPREPLY=($(IFS=' '; compgen -W "$(_airlock_values "$prev")" -- "$cur"))
    return 0
  fi

  if [[ $cur == -* ]]; then
    COMPREPLY=($(IFS=' '; compgen -W "$(_airlock_options "$cmd" "$sub")" -- "$cur"))
    return 0
  fi

  if [[ -z $cmd ]]; then
    COMPREPLY=($(IFS=' '; compgen -W "$(_airlock_subcommands "")" -- "$cur"))
  elif [[ -z $sub && -n $(_airlock_subcommands "$cmd") ]]; then
    COMPREPLY=($(IFS=' '; compgen -W "$(_airlock_subcommands "$cmd")" -- "$cur"))
  else
    case $cmd:$sub in
      exec:|acp:)
        COMPREPLY=($(compgen -c -- "$cur")) ;;
      help:) (( positionals == 0 )) &&
        COMPREPLY=($(IFS=' '; compgen -W "$(_airlock_subcommands "")" -- "$cur")) ;;
      sandboxes:remove)
        COMPREPLY=($(compgen -W "$(_airlock_listed_names sandboxes)" -- "$cur")) ;;
      sandboxes:info|sandboxes:config)
        (( positionals == 0 )) && COMPREPLY=($(compgen -W "$(_airlock_listed_names sandboxes)" -- "$cur")) ;;
      templates:info|templates:remove)
        (( positionals == 0 )) && COMPREPLY=($(compgen -W "$(_airlock_listed_names templates)" -- "$cur")) ;;
      secrets:remove)
        (( positionals == 0 )) && COMPREPLY=($(compgen -W "$(_airlock_listed_names secrets)" -- "$cur")) ;;
    esac
  fi
}
complete -F _airlock airlock
