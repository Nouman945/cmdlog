# cmdlog shell hook for zsh. Sourced from ~/.zshrc.
# Appends records to a spool file: one when a command starts, one when it ends.

[[ -o interactive ]] || return 0
(( ${+__cmdlog_sid} )) && return 0
[[ ${ZSH_VERSION%%.*} -ge 5 ]] || return 0
zmodload zsh/datetime 2>/dev/null || return 0

typeset -g __cmdlog_dir=${CMDLOG_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/cmdlog}
[[ -d $__cmdlog_dir ]] || mkdir -p -m 700 $__cmdlog_dir 2>/dev/null
typeset -g __cmdlog_spool=$__cmdlog_dir/spool.log
typeset -g __cmdlog_sid=$$-$EPOCHSECONDS
typeset -g __cmdlog_t0=0 __cmdlog_cwd= __cmdlog_cmd=
typeset -g __cmdlog_ignore_file=${XDG_CONFIG_HOME:-$HOME/.config}/cmdlog/ignore
typeset -ga __cmdlog_ignore __cmdlog_defaults
# Lets `cmdlog star` find the last command of this terminal.
export CMDLOG_SESSION=$__cmdlog_sid

__cmdlog_load() {
  emulate -L zsh
  local line
  [[ -r $1 ]] || return 0
  for line in ${(f)"$(<$1)"}; do
    [[ $line == \#* ]] && continue
    __cmdlog_ignore+=($line)
  done
}
if [[ ${CMDLOG_DEFAULT_IGNORE:-1} != 0 ]]; then
  __cmdlog_load ${${(%):-%x}:A:h}/ignore.default
  __cmdlog_defaults=($__cmdlog_ignore)
fi

__cmdlog_ignored() {
  emulate -L zsh
  # =~ writes these, so they are kept local.
  local lc=${(L)1} p MATCH MBEGIN MEND
  local -a match mbegin mend
  for p in $__cmdlog_ignore; do
    { [[ $lc =~ $p ]] } 2>/dev/null && return 0
  done
  return 1
}

__cmdlog_preexec() {
  emulate -L zsh
  __cmdlog_cmd=
  local cmd=${1:-$3}
  # A command typed with a leading space is not logged.
  [[ -z $cmd || $cmd == [[:space:]]* ]] && return 0
  cmd=${cmd//[$'\x1e\x1f']/}
  __cmdlog_ignored $cmd && return 0
  __cmdlog_cmd=$cmd
  __cmdlog_cwd=$PWD
  __cmdlog_t0=$(( epochtime[1] * 1000000 + epochtime[2] / 1000 ))
  # >>| appends even when the user has set noclobber.
  print -rn -- "2"$'\x1f'"$__cmdlog_t0"$'\x1f'"$__cmdlog_sid"$'\x1f'"$PWD"$'\x1f'"$cmd"$'\x1e\n' \
    >>| $__cmdlog_spool 2>/dev/null
  return 0
}

__cmdlog_precmd() {
  local ec=$?
  emulate -L zsh
  # Reloaded at every prompt so a new rule applies to the next command.
  __cmdlog_ignore=($__cmdlog_defaults)
  __cmdlog_load $__cmdlog_ignore_file
  [[ -n $__cmdlog_cmd ]] || return 0
  local now=$(( epochtime[1] * 1000000 + epochtime[2] / 1000 ))
  print -rn -- "1"$'\x1f'"$__cmdlog_t0"$'\x1f'"$(( now - __cmdlog_t0 ))"$'\x1f'"$ec"$'\x1f'"$__cmdlog_sid"$'\x1f'"$__cmdlog_cwd"$'\x1f'"$__cmdlog_cmd"$'\x1e\n' \
    >>| $__cmdlog_spool 2>/dev/null
  __cmdlog_cmd=
  return 0
}

autoload -Uz add-zsh-hook
add-zsh-hook preexec __cmdlog_preexec
add-zsh-hook precmd __cmdlog_precmd
# First in line, so no other prompt hook can change $? before it is read.
precmd_functions=(__cmdlog_precmd ${precmd_functions:#__cmdlog_precmd})

# Alt+H: pick an old command with fzf and put it on the prompt. In zsh this key is run-help by default.
__cmdlog_pick() {
  emulate -L zsh
  local out
  out=$(command cmdlog pick) && [[ -n $out ]] && BUFFER=$out && CURSOR=${#BUFFER}
  zle reset-prompt
}
if (( $+commands[fzf] )) && [[ ${CMDLOG_KEY-unset} != "" ]]; then
  zle -N __cmdlog_pick
  bindkey ${CMDLOG_KEY:-'\eh'} __cmdlog_pick
fi

if (( $+functions[compdef] )); then
  _cmdlog() {
    (( CURRENT == 2 )) && compadd here today yesterday week s dirs top pick star starred unstar ignore ui forget stats
  }
  compdef _cmdlog cmdlog
fi
