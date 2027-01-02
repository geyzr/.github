# PostgreSQL with one database. The same steps as https://geyzr.com/use/postgres-hosting
set -euo pipefail
if [ ! -e /etc/rc.local ]; then
  printf '#!/bin/sh\nservice postgresql start\n' > /etc/rc.local
  chmod +x /etc/rc.local
fi
service postgresql status >/dev/null 2>&1 || /etc/rc.local
for i in $(seq 30); do su postgres -c 'psql -qAtc "select 1"' >/dev/null 2>&1 && break; sleep 1; done
if [ "$(su postgres -c "psql -qAtc \"select count(*) from pg_roles where rolname = 'app'\"")" = 0 ]; then
  P=$(od -An -N18 -tx1 /dev/urandom | tr -d ' \n')
  su postgres -c 'psql -q -v ON_ERROR_STOP=1' <<END
create role app login password '$P';
create database app owner app;
END
  echo
  echo "Your database, this is shown once:"
  echo "postgresql://app:$P@localhost:5432/app"
fi
echo
echo "PostgreSQL runs on port 5432 of the box."
echo "On your computer: geyzr forward NAME 5432, then use the address above."
