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

create_db fleet_sync
create_db restaurant_order
create_db restaurant_menu
create_db restaurant_booking
