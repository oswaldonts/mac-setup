# Puts the mac-setup CLI on PATH and keeps `vpn` as a shortcut for `mac-setup vpn`.
export PATH="${${(%):-%x}:A:h:h:h}/bin:$PATH"
vpn() { mac-setup vpn "${@:-status}"; }
