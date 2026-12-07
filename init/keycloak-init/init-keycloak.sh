#!/usr/bin/env bash
set -euo pipefail

KCADM="/opt/keycloak/bin/kcadm.sh"
REALM="${KEYCLOAK_REALM:-DEV}"

echo "Authenticating with Keycloak at ${KEYCLOAK_URL}..."
$KCADM config credentials \
  --server "${KEYCLOAK_URL}" \
  --realm master \
  --user "${KC_BOOTSTRAP_ADMIN_USERNAME}" \
  --password "${KC_BOOTSTRAP_ADMIN_PASSWORD}"

# 1. Create Realm (if it doesn't exist)
if $KCADM get "realms/${REALM}" >/dev/null 2>&1; then
  echo "Realm '${REALM}' already exists."
else
  echo "Creating realm '${REALM}'..."
  $KCADM create realms \
    -s realm="${REALM}" \
    -s enabled=true \
    -s displayName="Appointment System DEV realm"
fi

# 2. Create Backend / Service Client (Confidential - e.g., Spring Boot / Microservices)
BACKEND_CLIENT="appointment-system-dev"
if ! $KCADM get clients -r "${REALM}" -q clientId="${BACKEND_CLIENT}" | grep -q "\"clientId\" : \"${BACKEND_CLIENT}\""; then
  echo "Creating public client '${BACKEND_CLIENT}'..."
  $KCADM create clients -r "${REALM}" \
    -s clientId="${BACKEND_CLIENT}" \
    -s enabled=true \
    -s protocol=openid-connect \
    -s publicClient=true \
    -s standardFlowEnabled=false \
    -s directAccessGrantsEnabled=true \
    -s 'redirectUris=["http://localhost:8080/*"]' \
    -s 'webOrigins=["http://localhost:8080"]'
else
  echo "Client '${BACKEND_CLIENT}' already exists."
fi

# 3. Create Frontend / SPA Client (Public - e.g., React/Angular/Next.js)
FRONTEND_CLIENT="appointment-frontend"
if ! $KCADM get clients -r "${REALM}" -q clientId="${FRONTEND_CLIENT}" | grep -q "\"clientId\" : \"${FRONTEND_CLIENT}\""; then
  echo "Creating public client '${FRONTEND_CLIENT}'..."
  $KCADM create clients -r "${REALM}" \
    -s clientId="${FRONTEND_CLIENT}" \
    -s enabled=true \
    -s protocol=openid-connect \
    -s publicClient=true \
    -s standardFlowEnabled=true \
    -s directAccessGrantsEnabled=true \
    -s 'redirectUris=["http://localhost:3000/*","http://localhost:8080/*"]' \
    -s 'webOrigins=["http://localhost:3000","http://localhost:8080"]' \
    -s 'attributes={"pkce.code.challenge.method":"S256"}'
else
  echo "Client '${FRONTEND_CLIENT}' already exists."
fi

# 3.5 Add Audience Mapper so tokens include BACKEND_CLIENT in 'aud'
add_audience_mapper() {
  local TARGET_CLIENT_ID="$1"
  local AUDIENCE_CLIENT_ID="$2"
  local MAPPER_NAME="${AUDIENCE_CLIENT_ID}-audience"

  local CLIENT_UUID
  CLIENT_UUID=$($KCADM get clients -r "${REALM}" -q clientId="${TARGET_CLIENT_ID}" --fields id --format csv --noquotes)

  if [ -z "${CLIENT_UUID}" ]; then
    echo "Error: Could not find UUID for client '${TARGET_CLIENT_ID}'"
    return 1
  fi

  if ! $KCADM get "clients/${CLIENT_UUID}/protocol-mappers/models" -r "${REALM}" | grep -q "\"name\" : \"${MAPPER_NAME}\""; then
    echo "Adding audience mapper '${MAPPER_NAME}' to '${TARGET_CLIENT_ID}'..."
    $KCADM create "clients/${CLIENT_UUID}/protocol-mappers/models" -r "${REALM}" \
      -s name="${MAPPER_NAME}" \
      -s protocol=openid-connect \
      -s protocolMapper=oidc-audience-mapper \
      -s 'config."included.client.audience"="'"${AUDIENCE_CLIENT_ID}"'"' \
      -s 'config."id.token.claim"="false"' \
      -s 'config."access.token.claim"="true"'
  else
    echo "Audience mapper '${MAPPER_NAME}' already exists on '${TARGET_CLIENT_ID}'."
  fi
}

add_audience_mapper "${FRONTEND_CLIENT}" "${BACKEND_CLIENT}"
add_audience_mapper "${BACKEND_CLIENT}" "${BACKEND_CLIENT}"

# 3.6 Add Flat Realm Roles Mapper so tokens include top-level "roles": [...]
add_realm_roles_mapper() {
  local TARGET_CLIENT_ID="$1"
  local MAPPER_NAME="flat-realm-roles"

  local CLIENT_UUID
  CLIENT_UUID=$($KCADM get clients -r "${REALM}" -q clientId="${TARGET_CLIENT_ID}" --fields id --format csv --noquotes)

  if [ -z "${CLIENT_UUID}" ]; then
    echo "Error: Could not find UUID for client '${TARGET_CLIENT_ID}'"
    return 1
  fi

  if ! $KCADM get "clients/${CLIENT_UUID}/protocol-mappers/models" -r "${REALM}" | grep -q "\"name\" : \"${MAPPER_NAME}\""; then
    echo "Adding flat realm roles mapper '${MAPPER_NAME}' to '${TARGET_CLIENT_ID}'..."
    $KCADM create "clients/${CLIENT_UUID}/protocol-mappers/models" -r "${REALM}" \
      -s name="${MAPPER_NAME}" \
      -s protocol=openid-connect \
      -s protocolMapper=oidc-usermodel-realm-role-mapper \
      -s 'config."claim.name"="roles"' \
      -s 'config."jsonType.label"="String"' \
      -s 'config."multivalued"="true"' \
      -s 'config."id.token.claim"="true"' \
      -s 'config."access.token.claim"="true"' \
      -s 'config."userinfo.token.claim"="true"'
  else
    echo "Flat realm roles mapper '${MAPPER_NAME}' already exists on '${TARGET_CLIENT_ID}'."
  fi
}

add_realm_roles_mapper "${FRONTEND_CLIENT}"
add_realm_roles_mapper "${BACKEND_CLIENT}"

# 4. Create Realm Roles
for ROLE in ADMINISTATOR CUSTOMER TELLER; do
  if ! $KCADM get "roles/${ROLE}" -r "${REALM}" >/dev/null 2>&1; then
    echo "Creating realm role '${ROLE}'..."
    $KCADM create roles -r "${REALM}" -s name="${ROLE}"
  fi
done

# 5. Create a default test user (username: testuser / password: password)
TEST_USER="testuser"
if ! $KCADM get users -r "${REALM}" -q username="${TEST_USER}" | grep -q "\"username\" : \"${TEST_USER}\""; then
  echo "Creating test user '${TEST_USER}'..."
  $KCADM create users -r "${REALM}" \
    -s username="${TEST_USER}" \
    -s email="testuser@appointment.local" \
    -s firstName="Test" \
    -s lastName="User" \
    -s enabled=true \
    -s emailVerified=true

  $KCADM set-password -r "${REALM}" \
    --username "${TEST_USER}" \
    --new-password "password"

  $KCADM add-roles -r "${REALM}" \
    --uusername "${TEST_USER}" \
    --rolename CUSTOMER
fi

echo "Keycloak initialization complete for realm '${REALM}'!"