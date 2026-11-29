#!/bin/bash

set -e

psql -v ON_ERROR_STOP=1 --username "${POSTGRES_USER}" --dbname "${POSTGRES_DB}" <<-EOSQL
    CREATE database appointment_db;
    CREATE database branch_db;
    CREATE database auth_db;
EOSQL