_airlock_claude() {
  local cur=${COMP_WORDS[COMP_CWORD]} prev=${COMP_WORDS[COMP_CWORD-1]}
  local i word exec_given= double_dash=0 used=" "
  COMPREPLY=()
  for (( i = 1; i < COMP_CWORD; i++ )); do
    word=${COMP_WORDS[i]}
    case $word in
      --) double_dash=$i; break ;;
      --mount-rw|--mount-ro) (( i++ )) ;;
      -x|--exec) exec_given=1 ;;
    esac
    used+="$word "
  done

  if (( double_dash > 0 )) && [[ -n $exec_given ]] && type _command_offset >/dev/null 2>&1; then
    compopt +o filenames
    _command_offset $(( double_dash + 1 ))
    return 0
  fi

  local IFS=$'\n'
  if (( double_dash > 0 )); then
    if [[ -n $exec_given ]] && (( COMP_CWORD == double_dash + 1 )); then
      COMPREPLY=($(compgen -c -- "$cur"))
    else
      COMPREPLY=($(compgen -f -- "$cur"))
    fi
    return 0
  fi

  if [[ $cur == = && ( $prev == --mount-rw || $prev == --mount-ro ) ]]; then
    COMPREPLY=($(compgen -d))
    return 0
  fi
  if [[ $prev == = ]] && (( COMP_CWORD >= 2 )); then
    prev=${COMP_WORDS[COMP_CWORD-2]}
  fi
  case $prev in
    --mount-rw|--mount-ro)
      COMPREPLY=($(compgen -d -- "$cur"))
      return 0 ;;
  esac

  local options=() pair
  for pair in "-M --no-monitor" "-T --no-tmux" "-r --rebuild" \
      "-c --remote-control" "-x --exec" "-h --help"; do
    [[ $used == *" ${pair% *} "* || $used == *" ${pair#* } "* ]] || options+=("${pair% *}" "${pair#* }")
  done
  options+=(--mount-rw --mount-ro --)
  COMPREPLY=($(compgen -W "${options[*]}" -- "$cur"))
}
complete -o filenames -F _airlock_claude airlock-claude
