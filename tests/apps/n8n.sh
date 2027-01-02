# n8n, for workflows. The same steps as https://geyzr.com/use/n8n-hosting
set -euo pipefail
if [ ! -e /swapfile ]; then
  fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile >/dev/null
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
command -v n8n >/dev/null || npm install -g --legacy-peer-deps --no-fund --no-audit --allow-scripts=sqlite3,isolated-vm,msgpackr-extract n8n
if [ ! -e /etc/rc.local ]; then
  cat > /etc/rc.local <<'END'
#!/bin/sh
swapon /swapfile
export HOME=/root NODE_ENV=production
export N8N_LISTEN_ADDRESS=127.0.0.1
while true; do
  n8n start
  sleep 10
done
END
  chmod +x /etc/rc.local
  setsid /etc/rc.local > /var/log/rc.local.log 2>&1 &
fi
for i in $(seq 150); do curl -fsS -o /dev/null http://127.0.0.1:5678/healthz 2>/dev/null && break; sleep 1; done
curl -fsS -o /dev/null http://127.0.0.1:5678/healthz
echo
echo "n8n runs on port 5678 of the box. You make its owner account on the first page."
echo "On your computer: geyzr forward NAME 5678, then open http://localhost:5678"
