#!/bin/sh
set -e

export VAULT_ADDR="http://vault:8200"
export VAULT_TOKEN="root-dev-token"

echo "Waiting for Vault to become ready..."
until vault status >/dev/null 2>&1; do
    sleep 1
done


# Ensure KV v2 engine is mounted at secret/
#vault secrets enable -path=secret -version=2 kv >/dev/null 2>&1 || true

echo "Seeding KV secrets into Vault..."

# Shared db password for all services. THIS IS NOT RECOMMENDED BUT FOR DEMO PURPOSES NO NEED TO CREATE A PATH FOR EACH SERVICE ON KV
vault kv put secret/appointment-system/shared/dev db_password="postgres"
vault kv put secret/appointment-system/auth-service/dev appointment_client_secret="zUVbbz_Zb7HOp6WwKsQupH5K3RLqddG3BdufXFYJxxU"

echo "Vault seeding completed successfully."