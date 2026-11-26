#!/usr/bin/env bash
# Local shared infrastructure — PostgreSQL, Redis, Kafka, Neo4j, MinIO, LGTM (OTel/Tempo/Loki/Prometheus/Grafana)
# Safe to run multiple times; skips containers that are already running.
# Usage: ./examples/infra/run.sh [up|down|destroy|status]

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NETWORK=testmesh-example-infra
PREFIX=testmesh-example
OWNER_LABEL=io.testmesh.examples.infra
POSTGRES_PORT=${TESTMESH_EXAMPLE_POSTGRES_PORT:-5432}
REDIS_PORT=${TESTMESH_EXAMPLE_REDIS_PORT:-6379}
ACTION=${1:-up}

create_network() {
  local owner
  if owner=$(docker network inspect --format "{{ index .Labels \"$OWNER_LABEL\" }}" "$NETWORK" 2>/dev/null); then
    if [[ "$owner" != true ]]; then
      echo "Refusing to use unowned network $NETWORK" >&2
      exit 1
    fi
  else
    echo "Creating network $NETWORK"
    docker network create --label "$OWNER_LABEL=true" "$NETWORK"
  fi
}

# A matching name alone does not make a container or volume ours.
start_existing() {
  local name="$PREFIX-$1"
  local owner
  if ! owner=$(docker container inspect --format "{{ index .Config.Labels \"$OWNER_LABEL\" }}" "$name" 2>/dev/null); then
    return 1
  fi
  if [[ "$owner" != true ]]; then
    echo "Refusing to start unowned container $name" >&2
    exit 1
  fi
  if [[ "$(docker container inspect --format '{{.State.Running}}' "$name")" == true ]]; then
    echo "$name already running"
  else
    docker start "$name"
  fi
}

ensure_volume() {
  local name="$PREFIX-$1-data"
  local owner
  if owner=$(docker volume inspect --format "{{ index .Labels \"$OWNER_LABEL\" }}" "$name" 2>/dev/null); then
    if [[ "$owner" != true ]]; then
      echo "Refusing to use unowned volume $name" >&2
      exit 1
    fi
  else
    docker volume create --label "$OWNER_LABEL=true" "$name" >/dev/null
  fi
}

start_postgres() {
  if start_existing postgres; then return; fi
  docker run -d \
    --name "$PREFIX-postgres" \
    --label "$OWNER_LABEL=true" \
    --network-alias postgres \
    --network "$NETWORK" \
    -p "127.0.0.1:$POSTGRES_PORT:5432" \
    -e POSTGRES_USER=root \
    -e POSTGRES_PASSWORD=admin \
    -e POSTGRES_DB=postgres \
    -v "$PREFIX-postgres-data":/var/lib/postgresql/data \
    timescale/timescaledb:latest-pg15
}

start_redis() {
  if start_existing redis; then return; fi
  docker run -d \
    --name "$PREFIX-redis" \
    --label "$OWNER_LABEL=true" \
    --network-alias redis \
    --network "$NETWORK" \
    -p "127.0.0.1:$REDIS_PORT:6379" \
    -v "$PREFIX-redis-data":/data \
    redis:7-alpine
}

start_kafka() {
  if start_existing kafka; then return; fi
  docker run -d \
    --name "$PREFIX-kafka" \
    --label "$OWNER_LABEL=true" \
    --network-alias kafka \
    --network "$NETWORK" \
    -p 127.0.0.1:9092:9093 \
    -e CLUSTER_ID='MkU3OEVBNTcwNTJENDM2Qk' \
    -e KAFKA_NODE_ID=1 \
    -e KAFKA_PROCESS_ROLES=broker,controller \
    -e KAFKA_CONTROLLER_QUORUM_VOTERS='1@kafka:29093' \
    -e KAFKA_LISTENER_SECURITY_PROTOCOL_MAP='CONTROLLER:PLAINTEXT,PLAINTEXT:PLAINTEXT,PLAINTEXT_HOST:PLAINTEXT' \
    -e KAFKA_LISTENERS='PLAINTEXT://kafka:9092,CONTROLLER://kafka:29093,PLAINTEXT_HOST://0.0.0.0:9093' \
    -e KAFKA_ADVERTISED_LISTENERS='PLAINTEXT://kafka:9092,PLAINTEXT_HOST://localhost:9092' \
    -e KAFKA_CONTROLLER_LISTENER_NAMES=CONTROLLER \
    -e KAFKA_OFFSETS_TOPIC_REPLICATION_FACTOR=1 \
    -e KAFKA_AUTO_CREATE_TOPICS_ENABLE=true \
    confluentinc/cp-kafka:7.5.0
}

start_neo4j() {
  if start_existing neo4j; then return; fi
  docker run -d \
    --name "$PREFIX-neo4j" \
    --label "$OWNER_LABEL=true" \
    --network-alias neo4j \
    --network "$NETWORK" \
    -p 127.0.0.1:7474:7474 \
    -p 127.0.0.1:7687:7687 \
    -e NEO4J_AUTH=neo4j/testmesh \
    -e NEO4J_PLUGINS='["apoc"]' \
    -v "$PREFIX-neo4j-data":/data \
    neo4j:5-community
}

start_minio() {
  if start_existing minio; then return; fi
  docker run -d \
    --name "$PREFIX-minio" \
    --label "$OWNER_LABEL=true" \
    --network-alias minio \
    --network "$NETWORK" \
    -p 127.0.0.1:9000:9000 \
    -p 127.0.0.1:9001:9001 \
    -e MINIO_ROOT_USER=minioadmin \
    -e MINIO_ROOT_PASSWORD=minioadmin \
    -v "$PREFIX-minio-data":/data \
    minio/minio:latest server /data --console-address ":9001"
}

start_otel_collector() {
  if start_existing otel-collector; then return; fi
  docker run -d \
    --name "$PREFIX-otel-collector" \
    --label "$OWNER_LABEL=true" \
    --network-alias otel-collector \
    --network "$NETWORK" \
    -p 127.0.0.1:4317:4317 \
    -p 127.0.0.1:4318:4318 \
    -p 127.0.0.1:8888:8888 \
    -v "$SCRIPT_DIR/otel-collector.yaml:/etc/otelcol-contrib/config.yaml:ro" \
    otel/opentelemetry-collector-contrib:latest
}

start_tempo() {
  if start_existing tempo; then return; fi
  docker run -d \
    --name "$PREFIX-tempo" \
    --label "$OWNER_LABEL=true" \
    --network-alias tempo \
    --network "$NETWORK" \
    -p 127.0.0.1:3200:3200 \
    -v "$SCRIPT_DIR/tempo.yaml:/etc/tempo.yaml:ro" \
    -v "$PREFIX-tempo-data":/tmp/tempo \
    grafana/tempo:latest \
    -config.file=/etc/tempo.yaml
}

start_loki() {
  if start_existing loki; then return; fi
  docker run -d \
    --name "$PREFIX-loki" \
    --label "$OWNER_LABEL=true" \
    --network-alias loki \
    --network "$NETWORK" \
    -p 127.0.0.1:3100:3100 \
    -v "$SCRIPT_DIR/loki.yaml:/etc/loki/config.yaml:ro" \
    -v "$PREFIX-loki-data":/loki \
    grafana/loki:latest \
    -config.file=/etc/loki/config.yaml
}

start_prometheus() {
  if start_existing prometheus; then return; fi
  docker run -d \
    --name "$PREFIX-prometheus" \
    --label "$OWNER_LABEL=true" \
    --network-alias prometheus \
    --network "$NETWORK" \
    -p 127.0.0.1:9090:9090 \
    -v "$SCRIPT_DIR/prometheus.yaml:/etc/prometheus/prometheus.yml:ro" \
    -v "$PREFIX-prometheus-data":/prometheus \
    prom/prometheus:latest \
    --config.file=/etc/prometheus/prometheus.yml \
    --web.enable-remote-write-receiver
}

start_grafana() {
  if start_existing grafana; then return; fi
  docker run -d \
    --name "$PREFIX-grafana" \
    --label "$OWNER_LABEL=true" \
    --network-alias grafana \
    --network "$NETWORK" \
    -p 127.0.0.1:3002:3000 \
    -e GF_AUTH_ANONYMOUS_ENABLED=true \
    -e GF_AUTH_ANONYMOUS_ORG_ROLE=Admin \
    -v "$SCRIPT_DIR/grafana:/etc/grafana/provisioning/datasources:ro" \
    -v "$PREFIX-grafana-data":/var/lib/grafana \
    grafana/grafana:latest
}

case "$ACTION" in
  up)
    create_network
    for service in postgres redis neo4j minio tempo loki prometheus grafana; do ensure_volume "$service"; done
    start_postgres
    start_redis
    start_kafka
    start_neo4j
    start_minio
    start_otel_collector
    start_tempo
    start_loki
    start_prometheus
    start_grafana
    echo ""
    echo "PostgreSQL   postgresql://root:admin@localhost:$POSTGRES_PORT/postgres"
    echo "Redis        redis://localhost:$REDIS_PORT"
    echo "Kafka        localhost:9092"
    echo "Neo4j        bolt://localhost:7687 (browser: http://localhost:7474)"
    echo "MinIO        http://localhost:9000 (console: http://localhost:9001)"
    echo "OTel         grpc://localhost:4317  http://localhost:4318"
    echo "Tempo        http://localhost:3200"
    echo "Loki         http://localhost:3100"
    echo "Prometheus   http://localhost:9090"
    echo "Grafana      http://localhost:3002  (anonymous admin)"
    ;;
  down)
    echo "Stopping TestMesh example containers (data volumes preserved)"
    containers=$(docker ps -q --filter "label=$OWNER_LABEL=true")
    while IFS= read -r id; do
      [[ -z "$id" ]] || docker stop "$id"
    done <<< "$containers"
    ;;
  destroy)
    echo "Removing TestMesh example containers and volumes"
    containers=$(docker ps -aq --filter "label=$OWNER_LABEL=true")
    while IFS= read -r id; do
      [[ -z "$id" ]] || docker rm -f "$id"
    done <<< "$containers"
    volumes=$(docker volume ls -q --filter "label=$OWNER_LABEL=true")
    while IFS= read -r volume; do
      [[ -z "$volume" ]] || docker volume rm "$volume"
    done <<< "$volumes"
    ;;
  status)
    docker ps -a --filter "label=$OWNER_LABEL=true" \
      --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
    ;;
  *)
    echo "Usage: $0 [up|down|destroy|status]"
    exit 1
    ;;
esac
