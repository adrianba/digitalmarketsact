#!/bin/sh
set -eu

image="${1:?Usage: test-nginx.sh IMAGE}"
container=$(docker run -d --rm -p 127.0.0.1::80 "$image")
trap 'docker stop "$container" >/dev/null' EXIT
port=$(docker port "$container" 80/tcp)
base="http://$port"

docker exec "$container" nginx -t
curl -sS --retry 10 --retry-all-errors --retry-delay 1 --max-time 2 -o /dev/null "$base/"

check() {
    host=$1
    path=$2
    expected_status=$3
    expected_location=$4
    response=$(curl -sS -D - -o /dev/null -H "Host: $host" \
        -H 'X-Forwarded-Proto: https' "$base$path" | tr -d '\r')
    status=$(printf '%s\n' "$response" | awk 'NR == 1 {print $2}')
    location=$(printf '%s\n' "$response" | awk 'tolower($1) == "location:" {print $2}')
    if [ "$status" != "$expected_status" ] || [ "$location" != "$expected_location" ]; then
        echo "Unexpected response for $host$path: status=$status location=$location" >&2
        exit 1
    fi
}

check www.digitalmarketsact.com '/5/?test=1&other=2' 301 'https://digitalmarketsact.com/5/?test=1&other=2'
check digitalmarketsact.com / 200 ''
check dma.bz '/5/?test=1' 301 'https://digitalmarketsact.com/5/?test=1'
check www.dma.bz '/5/?test=1' 301 'https://digitalmarketsact.com/5/?test=1'
check www.example.org / 301 'http://example.org/'
echo 'nginx redirect checks passed'
