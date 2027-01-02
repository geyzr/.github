#!/bin/bash
# Installs one ready app in a fresh Ubuntu, like a box does: try.sh APP PORT PACKAGES
set -euo pipefail
cd "$(dirname "$0")"
app=$1 port=$2 packages=$3
docker rm -f try >/dev/null 2>&1 || true
# At every start it runs /etc/rc.local, as a box does.
docker run -d --name try ubuntu:24.04 sh -c '[ ! -x /etc/rc.local ] || setsid /etc/rc.local >/var/log/rc.local.log 2>&1 & exec sleep infinity' >/dev/null
docker cp "$app.sh" try:/root/app.sh
# A container cannot switch swap on, and this machine has enough memory.
docker exec try sh -c 'for p in swapon mkswap; do printf "#!/bin/sh\nexit 0\n" > /usr/local/sbin/$p && chmod +x /usr/local/sbin/$p; done'
# shellcheck disable=SC2086 # a list of names
docker exec -e DEBIAN_FRONTEND=noninteractive try sh -c "apt-get -q update && apt-get -q install -y --no-install-recommends $packages" >/tmp/apt.log 2>&1 || { tail -20 /tmp/apt.log; exit 1; }
hide() { sed -E "s/(password is '?).*/\1(hidden)/; s#(app:)[0-9a-f]+@#\1(hidden)@#"; }
answers() {
	for _ in $(seq 90); do docker exec try timeout 2 bash -c "</dev/tcp/127.0.0.1/$port" 2>/dev/null && return; sleep 1; done
	echo "$app does not answer on port $port"
	docker exec try tail -30 /var/log/rc.local.log || true
	return 1
}
start=$SECONDS
timeout 900 docker exec -w /root try bash /root/app.sh 2>&1 </dev/null | hide
echo "installed in $((SECONDS - start)) s"
answers
timeout 300 docker exec -w /root try bash -x /root/app.sh </dev/null >/tmp/again.log 2>&1 || { hide </tmp/again.log | tail -15; exit 1; }
echo "a second setup does no harm"
docker restart -t 5 try >/dev/null
answers
echo "$app is back after a restart"
