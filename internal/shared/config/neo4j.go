package config

type Neo4jConfig struct {
	URI      string
	User     string
	Password string
	Database string // Neo4j database name (default: "neo4j")
	MaxConns int
}
