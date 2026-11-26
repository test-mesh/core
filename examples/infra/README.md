# Example infrastructure

Run these commands from the Core checkout:

```sh
./examples/infra/run.sh up
docker compose -f examples/docker-compose.services.yml up -d
```

The infrastructure containers have dedicated names and share the
`testmesh-example-infra` network. The demo services reach dependencies
through aliases such as `postgres`, `redis`, and `kafka`. Host ports bind to
loopback. If you already run Postgres and Redis on their default ports, use:

```sh
TESTMESH_EXAMPLE_POSTGRES_PORT=15432 TESTMESH_EXAMPLE_REDIS_PORT=16379 \
  ./examples/infra/run.sh up
```

Pass those port numbers to flows that connect from the host. Containers on
the example network still use the standard internal ports.

`status` lists the infrastructure created by the script. `down` stops it
and preserves volumes. `destroy` removes the labeled example infrastructure
containers and their data volumes. To stop the demo services, use the
same Compose file with `down`.

Studio uses its own services. Its Compose deployment is in the Studio repository.
