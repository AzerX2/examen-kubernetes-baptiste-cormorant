# Moteur "database" : crée à la demande des comptes SQL temporaires en lecture seule.

data "sops_file" "db" {
  source_file = "${local.manifests}/database/secret.sops.yaml"
}

resource "vault_mount" "database" {
  path        = "database"
  type        = "database"
  description = "Identifiants dynamiques CockroachDB"
}

# CockroachDB parle le protocole PostgreSQL : le plugin PostgreSQL convient.
resource "vault_database_secret_backend_connection" "cockroachdb" {
  backend       = vault_mount.database.path
  name          = "tpkubernetes"
  allowed_roles = ["ro"]

  disable_automated_rotation = true # consigne du sujet : pas de rotation automatique

  postgresql {
    connection_url = "postgresql://{{username}}:{{password}}@${local.db_host}:26257/tpkubernetes?sslmode=require"
    username       = data.sops_file.db.data["stringData.VAULT_DB_USER"]
    password       = data.sops_file.db.data["stringData.VAULT_DB_PASSWORD"]
  }
}

resource "vault_database_secret_backend_role" "ro" {
  backend     = vault_mount.database.path
  name        = "ro"
  db_name     = vault_database_secret_backend_connection.cockroachdb.name
  default_ttl = 3600  # 1 h
  max_ttl     = 86400 # 24 h

  # Requêtes SQL du sujet
  creation_statements = [<<-SQL
    CREATE ROLE "{{name}}" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}';
    GRANT CONNECT ON DATABASE tpkubernetes TO "{{name}}";
    GRANT USAGE ON SCHEMA public TO "{{name}}";
    GRANT SELECT ON ALL TABLES IN SCHEMA public TO "{{name}}";
    ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT SELECT ON TABLES TO "{{name}}";
  SQL
  ]
  revocation_statements = [<<-SQL
    REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM "{{name}}";
    REVOKE USAGE ON SCHEMA public FROM "{{name}}";
    REVOKE CONNECT ON DATABASE tpkubernetes FROM "{{name}}";
    DROP ROLE IF EXISTS "{{name}}";
  SQL
  ]
  rollback_statements = [<<-SQL
    DROP ROLE IF EXISTS "{{name}}";
  SQL
  ]
}

resource "vault_policy" "db_ro" {
  name   = "todolist-db-ro"
  policy = <<-EOT
    path "database/creds/ro" {
      capabilities = ["read"]
    }
  EOT
}
