# Appointment System Auth Server

Centralized OAuth 2.1 / OpenID Connect authorization server for the **Appointment Booking System** microservices ecosystem, built with Spring Boot and Spring Authorization Server. It manages user authentication, role-based access control (RBAC), token issuance, and OAuth2 registered client provisioning, while sourcing externalized configuration and secrets from Spring Cloud Config Server and HashiCorp Vault.

## Capabilities & Architecture

* **Core Responsibilities:**
  * User Registration
  * Password Recovery
  * Access Token Generation
* **Authentication & Persistence:**
  * Built on top of [Spring Authorization Server](https://spring.io/projects/spring-authorization-server), leveraging user details persisted in the managed database.
  * Supports persisting users to any DBMS by providing a `UserDetailsService` bean to authenticate users and a `PasswordEncoder` bean to salt and hash passwords.
* **Database Migrations & Client Preloading:**
  * Database tables for OAuth2 Authorization Server clients are managed and persisted using [Flyway](https://www.red-gate.com/products/flyway/).
  * The public OAuth2 client for the UI is preloaded on application startup via `DatabaseInitializer`.
* **Inter-Service Communication:**
  * Downstream services requiring data from the auth server must act as clients communicating over the [gRPC](https://grpc.io/) protocol.

---

## Tech Stack & Dependencies

* **Java:** 25
* **Spring Boot:** 4.1.2
* **Spring Cloud:** 2025.1.4 (`spring-cloud-starter-config`, `spring-cloud-starter-vault-config`)
* **Security & Auth:** Spring Security, [Spring Authorization Server](https://spring.io/projects/spring-authorization-server) (`spring-boot-starter-oauth2-authorization-server`)
* **Database & Migrations:** PostgreSQL, Spring Data JDBC (`spring-boot-starter-data-jdbc`), [Flyway](https://www.red-gate.com/products/flyway/) (`flyway-database-postgresql`), H2 (test scope)
* **Messaging & RPC:** Apache Kafka (`spring-boot-starter-kafka`), [gRPC](https://grpc.io/) Server (`spring-boot-starter-grpc-server`)
* **API Documentation:** SpringDoc OpenAPI (`springdoc-openapi-starter-webmvc-ui` 3.2.0)
* **Observability:** Spring Boot Actuator (`health`, `probes` with liveness & readiness states)
* **Internal Shared Libraries:**
  * `co.appointment.shared:appointment-system-shared:1.0.0`
  * `za.co:code-format:1.0.0`
* **Build & Code Quality:**
  * Maven (`spring-boot-maven-plugin`)
  * Checkstyle (`maven-checkstyle-plugin` 3.6.0 with `custom_check_style.xml`)
  * Spotless (`spotless-maven-plugin` 3.10.4 with Palantir Java Format 2.102.0 and POM sorting)

---

## Configuration Overview

* **Application Name:** `@project.artifactId@` (resolved via Maven resource filtering, e.g., `auth-server`)
* **Server Binding:** `127.0.0.1:9000` (`http://localhost:9000`)
* **Config Server URI:** `http://localhost:8888` (`spring.config.import: configserver:http://localhost:8888`)
* **HashiCorp Vault:**
  * **URI:** `http://localhost:8200`
  * **Authentication:** `TOKEN` (`${VAULT_TOKEN}`)
  * **KV Backend:** `secret` (`default-context` and `application-name` disabled/empty in favor of explicit `spring.config.import` paths)
  * **Vault Paths Imported:**
    * `vault://secret/appointment-system/shared/dev`
    * `vault://secret/appointment-system/auth-service/dev`
* **Startup Database Seeding (`DatabaseInitializer`):**
  * **Default Roles:** Seeds `ADMIN`, `TELLER`, and `CUSTOMER` roles via `RoleRepository` if not already present.
  * **OAuth2 Registered Clients:** Reads client definitions from `AppConfigProperties`, validates required fields (`clientId`, authentication methods, grant types, redirect URIs), encodes client secrets, configures PKCE (`requireProofKey`) and token TTLs (access token in minutes, refresh token in days), and persists new clients (including the preloaded UI public client) to `RegisteredClientRepository`.
* **Actuator Endpoints Exposed:** `/actuator/health`, `/actuator/health/liveness`, `/actuator/health/readiness`

---

## Prerequisites

* JDK 25+
* Maven 3.9+ (or Maven Wrapper)
* Running instance of **Spring Cloud Config Server** (`http://localhost:8888`)
* Running instance of **HashiCorp Vault** (`http://localhost:8200`) with the following required KV secrets loaded:
  * `db_password` at `secret/appointment-system/shared/dev`
  * `appointment_client_secret` at `secret/appointment-system/auth-service/dev`
* Running instances of **PostgreSQL** and **Apache Kafka**
* Access to internal Maven artifacts (`co.appointment.shared:appointment-system-shared` and `za.co:code-format`)

---

## Environment Variables

Before starting the server, configure the following required environment variables:

| Variable | Required | Example Value | Description |
| :--- | :---: | :--- | :--- |
| `SPRING_PROFILES_ACTIVE` | Yes | `default` | Active Spring profile(s) for the auth server. |
| `SPRING_CLOUD_CONFIG_LABEL` | Yes | `dev` | Git branch/label used by Spring Cloud Config Server to load the configuration. |
| `VAULT_TOKEN` | Yes | `hvs.xxxxxxxxxxxxxxxxxxxx` | Authentication token used to read secrets from HashiCorp Vault. |

---

## Running the Application

The server binds locally to **`127.0.0.1:9000`**.

### Windows
```shell
SET SPRING_PROFILES_ACTIVE=default
SET SPRING_CLOUD_CONFIG_LABEL=dev
SET VAULT_TOKEN=hvs.xxxxxxxxxxxxxxxxxxxx
mvn spring-boot:run
```
### Linux / macOS
```shell
export SPRING_PROFILES_ACTIVE=default
export SPRING_CLOUD_CONFIG_LABEL=dev
export VAULT_TOKEN=hvs.xxxxxxxxxxxxxxxxxxxx
mvn spring-boot:run
```
