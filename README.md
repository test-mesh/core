# TestMesh Core

Run YAML integration tests from a checkout or in CI. Core includes the CLI,
execution agent, runner, and plugin SDKs.

## Run from source

Install Go 1.25 or newer, then run:

```sh
go build -o bin/testmesh ./cli
./bin/testmesh --help
./bin/testmesh validate path/to/flow.yaml
./bin/testmesh run path/to/flow.yaml
go test ./...
```

Build the remote execution agent with `go build -o bin/testmesh-agent ./agent`.
See the [agent guide](agent/README.md) for deployment and runner configuration.

The [example infrastructure](examples/infra/README.md) is optional and runs separately from Studio.

## Repository layout

| Path | Contents |
| --- | --- |
| `cli/` | TestMesh commands and the loopback bridge for local Studio workspaces |
| `agent/` | Agent executable for running tests near the systems under test |
| `internal/runner/` | Execution engine, actions, assertions, mocks, and YAML parsing |
| `internal/storage/` | Flow, execution, and mock contracts used by the runtime |
| `plugins/` | SDKs and example plugins |
| `examples/` and `demo-services/` | Sample flows and services |

The separate Studio repository owns the dashboard, Team API, and database
migrations. Start Studio first, then run `testmesh studio /path/to/checkout` to
open the dashboard’s YAML workbench. Core connects to
`http://127.0.0.1:8080` by default. Use `--dashboard-url` for another local port.
The Portal repository owns the public website and product documentation.
