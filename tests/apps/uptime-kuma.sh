# Uptime Kuma, which watches sites. The same steps as https://geyzr.com/use/uptime-kuma-hosting
set -euo pipefail
if [ ! -e /swapfile ]; then
  fallocate -l 1G /swapfile && chmod 600 /swapfile && mkswap /swapfile >/dev/null
fi
grep -q ^/swapfile /proc/swaps || swapon /swapfile
if [ ! -x /usr/local/bin/node ]; then
  cd /tmp
  W=https://nodejs.org/dist/latest-v24.x
  F=$(curl -fsS $W/SHASUMS256.txt | grep -o 'node-.*-linux-x64.tar.xz')
  curl -fsSO $W/$F
  curl -fsS $W/SHASUMS256.txt | grep $F | sha256sum -c
  tar -xJf $F -C /usr/local --strip-components=1
  rm -f $F
fi
id kuma >/dev/null 2>&1 || useradd -m -s /bin/bash kuma
if [ ! -e /home/kuma/app/dist/index.html ]; then
  su - kuma <<'END'
set -euo pipefail
V=2.5.14
rm -rf app uptime-kuma-$V
curl -fsSL https://github.com/louislam/uptime-kuma/archive/refs/tags/$V.tar.gz | tar xz
mv uptime-kuma-$V app && cd app
npm ci --omit dev --no-audit --no-fund
npm run download-dist
END
fi
if [ ! -e /etc/rc.local ]; then
  cat > /etc/rc.local <<'END'
#!/bin/sh
swapon /swapfile
cd /home/kuma/app
while true; do
  su kuma -c 'UPTIME_KUMA_HOST=127.0.0.1 UPTIME_KUMA_DB_TYPE=sqlite exec node server/server.js'
  sleep 5
done
END
  chmod +x /etc/rc.local
  setsid /etc/rc.local > /var/log/rc.local.log 2>&1 &
fi
for i in $(seq 90); do curl -fsS -o /dev/null http://127.0.0.1:3001 2>/dev/null && break; sleep 1; done
curl -fsS -o /dev/null http://127.0.0.1:3001
echo
echo "Uptime Kuma runs on port 3001 of the box. You make its account on the first page."
echo "On your computer: geyzr forward NAME 3001, then open http://localhost:3001"
