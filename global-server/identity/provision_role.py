"""Infra-owned role provisioning on the existing shared PostgreSQL instance."""
import asyncio
import sys

# The script is mounted into the service's setup image, whose WORKDIR is /app.
sys.path.insert(0, '/app')
from sqlalchemy import text
from app.config import read_database_url, read_secret
from app.db.database import build_engine


async def main() -> None:
    engine = build_engine(read_database_url())
    try:
        async with engine.begin() as connection:
            await connection.execute(text('SELECT pg_advisory_xact_lock(:lock)'), {'lock': 8182052})
            # Keep the password in a bound parameter, never in the command line or logs.
            await connection.execute(text("SELECT set_config('identity.runtime_password', :password, true)"),
                                     {'password': read_secret('IDENTITY_RUNTIME_PASSWORD')})
            await connection.execute(text("""
                DO $$
                BEGIN
                    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'identity_app') THEN
                        EXECUTE format(
                            'CREATE ROLE identity_app LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION PASSWORD %L',
                            current_setting('identity.runtime_password')
                        );
                    END IF;
                END $$
            """))
        print('Identity runtime role provisioned; existing role credentials unchanged.')
    finally:
        await engine.dispose()


if __name__ == '__main__':
    asyncio.run(main())
