#!/bin/sh
# Starts an empty PostgreSQL server for the tests on this computer: sh server.sh /tmp/postgres-test
# It needs initdb and openssl. It cannot run as root. Stop it with: pg_ctl -D /tmp/postgres-test/data stop
set -e
d=${1:?give a new folder}
port=${2:-5599}
bin=$(dirname "$(command -v initdb || ls -d /usr/lib/postgresql/*/bin/initdb | tail -1)")
mkdir "$d"
cd "$d"
printf 'p@ss: %%/ü' > password
for name in ca other; do openssl req -x509 -newkey rsa:2048 -nodes -keyout $name.key -out $name.pem -days 3650 -subj "/CN=Test $name" 2>/dev/null; done
openssl req -newkey rsa:2048 -nodes -keyout server.key -out server.csr -subj "/CN=localhost" 2>/dev/null
printf 'subjectAltName=DNS:localhost\nbasicConstraints=CA:FALSE\n' > names
openssl x509 -req -in server.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 3650 -extfile names -out server.crt 2>/dev/null
chmod 600 server.key
"$bin/initdb" -D data -U tester -A scram-sha-256 --pwfile=password -E UTF8 --locale=C > /dev/null
cat >> data/postgresql.conf <<END
port = $port
ssl = on
ssl_cert_file = '$d/server.crt'
ssl_key_file = '$d/server.key'
unix_socket_directories = '$d'
max_connections = 60
DateStyle = 'German, DMY'
TimeZone = 'Asia/Tokyo'
END
cat > data/pg_hba.conf <<END
hostssl all only_tls all scram-sha-256
host all only_tls all reject
host all old_md5 all md5
host all old_plain all password
local all all scram-sha-256
host all all all scram-sha-256
END
"$bin/pg_ctl" -D data -l log -w start > /dev/null
PGPASSWORD=$(cat password) "$bin/psql" -q -h 127.0.0.1 -p "$port" -U tester postgres -c "create database tests" -c "create role only_tls login password 'tls'" -c "create role old_plain login password 'plain'" -c "set password_encryption = md5" -c "create role old_md5 login password 'md5'"
echo "export POSTGRES_TEST=$d POSTGRES_PORT=$port"
