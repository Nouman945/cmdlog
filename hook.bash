# cmdlog shell hook. Sourced from ~/.bashrc.
# Appends records to a spool file: one when a command starts, one when it ends.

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
__cmdlog_ignore_file=${XDG_CONFIG_HOME:-$HOME/.config}/cmdlog/ignore
__cmdlog_ignore=()
__cmdlog_defaults=()
# Lets `cmdlog star` find the last command of this terminal.
export CMDLOG_SESSION=$__cmdlog_sid

# With ignoredups a repeated command never reaches the history list, so it could not be logged.
# ignorespace is what keeps a command typed with a leading space out of the log, so it is always on.
HISTCONTROL=${HISTCONTROL//ignoreboth/ignorespace}
HISTCONTROL=${HISTCONTROL//ignoredups/}
[[ :$HISTCONTROL: == *:ignorespace:* ]] || HISTCONTROL=${HISTCONTROL:+$HISTCONTROL:}ignorespace

__cmdlog_load() {
  local line
  [[ -r $1 ]] || return 0
  while IFS= read -r line || [[ -n $line ]]; do
    [[ -z $line || $line == \#* ]] && continue
    __cmdlog_ignore+=("$line")
  done < "$1"
}
if [[ ${CMDLOG_DEFAULT_IGNORE:-1} != 0 ]]; then
  __cmdlog_load "${BASH_SOURCE[0]%/*}/ignore.default"
  __cmdlog_defaults=("${__cmdlog_ignore[@]}")
fi

__cmdlog_ignored() {
  local lc=${1,,} p
  for p in "${__cmdlog_ignore[@]}"; do
    [[ $lc =~ $p ]] && return 0
  done
  return 1
}

# Runs in a subshell from PS0, right before the command executes.
__cmdlog_start() {
  local h cmd
  [[ -n $__cmdlog_last ]] || return 0
  h=$(HISTTIMEFORMAT= builtin history 1)
  [[ $h =~ ^[[:space:]]*([0-9]+)\*?[[:space:]]+(.*)$ ]] || return 0
  # Same number as at the last prompt means the line did not enter the history (leading space).
  [[ ${BASH_REMATCH[1]} != "$__cmdlog_last" ]] || return 0
  cmd=${BASH_REMATCH[2]//[$'\x1e\x1f']/}
  __cmdlog_ignored "$cmd" && return 0
  printf '2\x1f%s\x1f%s\x1f%s\x1f%s\x1e\n' \
    "$__cmdlog_t0" "$__cmdlog_sid" "$PWD" "$cmd" >> "$__cmdlog_spool" 2>/dev/null
  return 0
}

# PS0 expands in the current shell right before a command runs. The arithmetic stores the start time, the substring prints nothing.
PS0+='${__cmdlog_z:$((__cmdlog_t0=${EPOCHREALTIME/[.,]/})):0}$(__cmdlog_start)'

__cmdlog_precmd() {
  local ec=$? now=${EPOCHREALTIME/[.,]/} t0=$__cmdlog_t0 cwd=$__cmdlog_cwd h num cmd dur
  __cmdlog_t0=0
  __cmdlog_cwd=$PWD
  # Reloaded at every prompt so a new rule applies to the next command.
  __cmdlog_ignore=("${__cmdlog_defaults[@]}")
  __cmdlog_load "$__cmdlog_ignore_file"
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
  __cmdlog_ignored "$cmd" && return $ec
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

complete -W "here today yesterday week s dirs top pick star starred unstar ignore ui forget stats" cmdlog 2>/dev/null
