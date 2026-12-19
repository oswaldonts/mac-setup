# Managed by scripts/alias.sh. One alias per line below the marker.
# This repo may be public: never put secrets, hosts or IPs in aliases.
_MAC_SETUP="${${(%):-%x}:A:h:h}"
_MAC_ALIASES="${${(%):-%x}:A}"
# `ali` is a function (not a script) so it can reload aliases in the current shell.
ali() {
  ALI_WRAPPED=1 "$_MAC_SETUP/scripts/alias.sh" "$@" || return $?
  [[ "$1" == rm ]] && unalias "$2" 2>/dev/null
  source "$_MAC_ALIASES"
}
# --- aliases ---
