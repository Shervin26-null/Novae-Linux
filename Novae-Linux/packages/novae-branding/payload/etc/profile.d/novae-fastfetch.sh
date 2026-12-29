# Display Novae identity once per interactive Bash session.
if [[ $- == *i* ]] && command -v fastfetch >/dev/null 2>&1 && [[ -z "${NOVAE_FASTFETCH_SHOWN:-}" ]]; then
  export NOVAE_FASTFETCH_SHOWN=1
  if [[ -f "${XDG_CONFIG_HOME:-$HOME/.config}/fastfetch/config.jsonc" ]]; then
    fastfetch
  else
    fastfetch --config /usr/share/fastfetch/config.jsonc
  fi
fi
