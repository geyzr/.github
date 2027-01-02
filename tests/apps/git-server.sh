# Forgejo, a Git server with a web page. The same steps as https://geyzr.com/use/forgejo-hosting
set -euo pipefail
cd /tmp
R=https://codeberg.org/api/v1/repos/forgejo/forgejo/releases/latest
V=$(curl -fsS $R | grep -o '"tag_name":"[^"]*' | cut -d'"' -f4 | tr -d v)
F=forgejo-$V-linux-amd64
curl -fsSLO https://codeberg.org/forgejo/forgejo/releases/download/v$V/$F
curl -fsSLO https://codeberg.org/forgejo/forgejo/releases/download/v$V/$F.sha256
sha256sum -c $F.sha256
install -m 755 $F /usr/local/bin/forgejo
rm -f $F $F.sha256
id git >/dev/null 2>&1 || useradd -m -s /bin/bash git
if [ ! -e /home/git/forgejo/custom/conf/app.ini ]; then
  su git -c 'mkdir -p ~/forgejo/custom/conf && cat > ~/forgejo/custom/conf/app.ini' <<'END'
APP_NAME = My Git
RUN_MODE = prod
WORK_PATH = /home/git/forgejo
[server]
HTTP_ADDR = 127.0.0.1
HTTP_PORT = 3000
ROOT_URL = http://localhost:3000/
DISABLE_SSH = true
LFS_START_SERVER = true
[database]
DB_TYPE = sqlite3
[service]
DISABLE_REGISTRATION = true
REQUIRE_SIGNIN_VIEW = true
[security]
INSTALL_LOCK = true
[repository]
DEFAULT_PRIVATE = private
END
fi
if [ ! -e /etc/rc.local ]; then
  cat > /etc/rc.local <<'END'
#!/bin/sh
while true; do
  su git -c 'cd /home/git/forgejo && exec forgejo web -w /home/git/forgejo'
  sleep 5
done
END
  chmod +x /etc/rc.local
  setsid /etc/rc.local > /var/log/rc.local.log 2>&1 &
fi
for i in $(seq 60); do curl -fsS -o /dev/null http://127.0.0.1:3000/user/login 2>/dev/null && break; sleep 1; done
curl -fsS -o /dev/null http://127.0.0.1:3000/user/login
if ! su git -c 'cd && forgejo admin user list -w ~/forgejo' | grep -qw me; then
  su git -c 'cd && forgejo admin user create -w ~/forgejo --admin --username me --email me@example.com --random-password'
fi
echo
echo "Forgejo $V runs on port 3000 of the box. Your name there is me."
echo "On your computer: geyzr forward NAME 3000, then open http://localhost:3000"
