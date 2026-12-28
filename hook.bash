# cmdlog shell hook. Sourced from ~/.bashrc.
# Appends one record per command to a spool file. No external program runs per command.

[[ $- == *i* ]] || return 0
[[ -z ${__cmdlog_sid:-} ]] || return 0
(( BASH_VERSINFO[0] >= 5 )) || return 0

__cmdlog_dir=${CMDLOG_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/cmdlog}
[[ -d $__cmdlog_dir ]] || mkdir -p -m 700 "$__cmdlog_dir" 2>/dev/null
__cmdlog_spool=$__cmdlog_dir/spool.log
__cmdlog_sid=$$-$EPOCHSECONDS
__cmdlog_cwd=$PWD
__cmdlog_t0=0
__cmdlog_last=
__cmdlog_z=x

# With ignoredups a repeated command never reaches the history list, so it could not be logged.
# ignorespace stays: a command typed with a leading space is not logged.
HISTCONTROL=${HISTCONTROL//ignoreboth/ignorespace}
HISTCONTROL=${HISTCONTROL//ignoredups/}

# PS0 expands in the current shell right before a command runs. The arithmetic stores the start time, the substring prints nothing.
PS0+='${__cmdlog_z:$((__cmdlog_t0=${EPOCHREALTIME/[.,]/})):0}'

__cmdlog_precmd() {
  local ec=$? now=${EPOCHREALTIME/[.,]/} t0=$__cmdlog_t0 cwd=$__cmdlog_cwd h num cmd dur
  __cmdlog_t0=0
  __cmdlog_cwd=$PWD
  h=$(HISTTIMEFORMAT= builtin history 1)
  [[ $h =~ ^[[:space:]]*([0-9]+)\*?[[:space:]]+(.*)$ ]] || { __cmdlog_last=${__cmdlog_last:-0}; return $ec; }
  num=${BASH_REMATCH[1]} cmd=${BASH_REMATCH[2]}
  # The first prompt of a shell only records where the history stands.
  if [[ -z $__cmdlog_last || $num == "$__cmdlog_last" ]]; then
    __cmdlog_last=$num
    return $ec
  fi
  __cmdlog_last=$num
  if (( t0 )); then dur=$(( now - t0 )); else t0=$now dur=; fi
  cmd=${cmd//[$'\x1e\x1f']/}
  printf '1\x1f%s\x1f%s\x1f%s\x1f%s\x1f%s\x1f%s\x1e\n' \
    "$t0" "$dur" "$ec" "$__cmdlog_sid" "$cwd" "$cmd" >> "$__cmdlog_spool" 2>/dev/null
  return $ec
}

if [[ ${PROMPT_COMMAND@a} == *a* ]]; then
  PROMPT_COMMAND=(__cmdlog_precmd "${PROMPT_COMMAND[@]}")
else
  PROMPT_COMMAND="__cmdlog_precmd${PROMPT_COMMAND:+;$PROMPT_COMMAND}"
fi

# Alt+H: pick an old command with fzf and put it on the prompt.
__cmdlog_pick() {
  local out
  out=$(command cmdlog pick) || return
  [[ -n $out ]] || return
  READLINE_LINE=$out
  READLINE_POINT=${#out}
}
if command -v fzf >/dev/null 2>&1; then
  bind -x "\"${CMDLOG_KEY:-\\eh}\": __cmdlog_pick" 2>/dev/null
fi

complete -W "here today yesterday week s dirs top pick ui forget stats" cmdlog 2>/dev/null
