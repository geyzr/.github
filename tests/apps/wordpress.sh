# WordPress with its own database. The same steps as https://geyzr.com/use/wordpress-hosting
set -euo pipefail
if [ ! -x /usr/local/bin/wp ]; then
  cd /tmp
  W=https://github.com/wp-cli/wp-cli/releases/latest/download
  V=$(curl -fsSI $W/x | grep -i ^location | grep -o 'v[0-9.]*[0-9]' | head -1)
  U=https://github.com/wp-cli/wp-cli/releases/download/$V/wp-cli-${V#v}.phar
  curl -fsSL -o wp.phar $U
  echo "$(curl -fsSL $U.sha512)  wp.phar" | sha512sum -c
  install -m 755 wp.phar /usr/local/bin/wp
  rm -f wp.phar
fi
cat > /etc/mysql/mariadb.conf.d/90-small.cnf <<'END'
[mysqld]
performance_schema = off
innodb_buffer_pool_size = 48M
max_connections = 20
skip-name-resolve
END
P=$(echo /etc/php/*/fpm)
cat > $P/pool.d/www.conf <<'END'
[www]
user = www-data
group = www-data
listen = /run/php-fpm.sock
listen.owner = www-data
pm = ondemand
pm.max_children = 4
pm.process_idle_timeout = 30s
php_admin_value[upload_max_filesize] = 64M
php_admin_value[post_max_size] = 64M
php_admin_value[memory_limit] = 128M
END
cat > /etc/nginx/sites-available/default <<'END'
server {
  listen 127.0.0.1:8080;
  root /var/www/site;
  index index.php;
  client_max_body_size 64m;
  absolute_redirect off;
  location / { try_files $uri $uri/ /index.php?$args; }
  location ~ /\.(?!well-known) { deny all; }
  location ~* /uploads/.*\.php$ { deny all; }
  location = /xmlrpc.php { deny all; }
  location ~ \.php$ {
    try_files $uri =404;
    include fastcgi_params;
    fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name;
    fastcgi_pass unix:/run/php-fpm.sock;
  }
}
END
F=$(basename $(ls /etc/init.d/php*-fpm))
if [ ! -e /etc/rc.local ]; then
  printf '#!/bin/sh\nservice mariadb start\nservice %s start\nservice nginx start\n' "$F" > /etc/rc.local
  chmod +x /etc/rc.local
fi
service mariadb status >/dev/null 2>&1 || service mariadb start
service "$F" restart >/dev/null
service nginx restart >/dev/null
S=/var/www/site
wp() { su -s /bin/bash www-data -c "cd $S && HOME=/tmp php -d memory_limit=256M /usr/local/bin/wp $*"; }
if [ ! -e $S/wp-config.php ]; then
  D=$(od -An -N18 -tx1 /dev/urandom | tr -d ' \n')
  mariadb -e "create database if not exists wp; create or replace user wp@localhost identified by '$D'; grant all on wp.* to wp@localhost"
  install -d -o www-data -g www-data $S
  wp core download --force
  wp config create --dbname=wp --dbuser=wp --dbpass=$D --extra-php <<'END'
if (($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https') $_SERVER['HTTPS'] = 'on';
define('DISALLOW_FILE_EDIT', true);
END
fi
if ! wp core is-installed; then
  A=$(od -An -N12 -tx1 /dev/urandom | tr -d ' \n')
  wp core install --url=http://localhost:8080 --title=Site --admin_user=me --admin_email=me@example.com --skip-email --admin_password=$A
  echo
  echo "Your name is me, your password is $A. This is shown once."
fi
curl -fsS -o /dev/null http://127.0.0.1:8080/wp-login.php
echo
echo "WordPress runs on port 8080 of the box."
echo "On your computer: geyzr forward NAME 8080, then open http://localhost:8080/wp-admin"
