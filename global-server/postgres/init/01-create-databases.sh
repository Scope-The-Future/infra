#!/bin/sh
# Runs once, when the postgres data volume is initialized.
#
# Each service that owns a schema gets its own database so their Alembic
# migrations do not collide in a shared `alembic_version` table:
#   fleet_sync          -> gateway-ws
#   restaurant_order    -> order-service
#   restaurant_menu     -> restaurant-menu-service
#   restaurant_booking  -> booking-service
#
# identity-service keeps using POSTGRES_DB (schema identity).
# Its migrations GRANT to the runtime role identity_app, so the role
# must exist before identity-migrate runs.
set -e

psql_admin() {
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" "$@"
}

create_db() {
    name="$1"
    if psql_admin -tAc "SELECT 1 FROM pg_database WHERE datname = '$name'" | grep -q 1; then
        echo "database $name already exists"
    else
        psql_admin -c "CREATE DATABASE \"$name\""
    fi
}

# Create the role if missing, then always sync its password.
create_role() {
    role="$1"
    password="$2"
    psql_admin -v role="$role" -v pw="$password" <<'SQL'
SELECT format('CREATE ROLE %I LOGIN', :'role')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'role')
\gexec
SELECT format('ALTER ROLE %I LOGIN PASSWORD %L', :'role', :'pw')
\gexec
SQL
}

create_db fleet_sync
create_db restaurant_order
create_db restaurant_menu
create_db restaurant_booking

identity_password="${IDENTITY_APP_PASSWORD:-}"
if [ -z "$identity_password" ] && [ -n "${IDENTITY_RUNTIME_PASSWORD_FILE:-}" ] && [ -f "$IDENTITY_RUNTIME_PASSWORD_FILE" ]; then
    identity_password=$(cat "$IDENTITY_RUNTIME_PASSWORD_FILE")
fi
create_role identity_app "${identity_password:-identity_app}"
