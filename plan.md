Create a Dockerfile to publish a docker image called once-pocketbase
The Docker image must be compatible with https://github.com/basecamp/once
It must provide https://github.com/pocketbase/pocketbase
It has to use this Caddyfile to support the health check of once
```
:80 {
    handle /up {
        header Content-Type text/plain; charset=utf-8
        respond `OK` 200
    }
}
```
Add the reverse proxy entry for pocketbase to the Caddyfile above
It need to use also https://github.com/benbjohnson/litestream to provide streaming replication to S3
It needs to be ARM64 image
It needs to https://github.com/darthsim/hivemind to start both Caddy and litestream that starts pocketbase
It has to use /storage for the persistent data
