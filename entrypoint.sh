#!/bin/sh
set -eu

mkdir -p /storage/pb_data /storage/pb_public

litestream restore \
	-config /etc/litestream.yml \
	-if-db-not-exists \
	-if-replica-exists \
	/storage/pb_data/data.db

exec litestream replicate \
	-config /etc/litestream.yml \
	-exec "pocketbase serve --http=0.0.0.0:8090 --dir=/storage/pb_data --publicDir=/storage/pb_public"
