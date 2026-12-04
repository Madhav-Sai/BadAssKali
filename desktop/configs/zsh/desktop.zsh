# >>> badasskali-desktop >>>
# $TARGET follows `settarget`, $VPNIP follows the active tun/wg interface
_bak_env_refresh() {
  export TARGET="$(cat ${XDG_STATE_HOME:-$HOME/.local/state}/badasskali/target 2>/dev/null)"
  export VPNIP="$(vpn ip 2>/dev/null)"
}
autoload -Uz add-zsh-hook && add-zsh-hook precmd _bak_env_refresh
alias t='settarget'
alias www='ls -1 /usr/share/windows-resources/binaries 2>/dev/null; python3 -m http.server 8000'
alias listen='rlwrap -cAr nc -lvnp'
alias myip='echo "LAN: $(ip -4 -o a s $(ip r s default | awk "{print \$5;exit}") | awk "{print \$4}")  VPN: ${VPNIP:-off}"'
# <<< badasskali-desktop <<<
