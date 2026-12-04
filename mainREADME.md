# Branch Appointment System

A microservices-based system that enables customers to schedule, manage, and receive notifications for branch appointments.

---

## Overview & Core Features

### Customers
* **Account Management:** Register and authenticate into the system.
* **Schedule Appointments:** Create new appointments with the option to select a preferred time slot.
* **Cancel Appointments:** Cancel existing appointments at any time—even after branch confirmation—by providing a cancellation reason.

### Branch Admins
* **Confirm Appointments:** Approve customer appointment requests, triggering a confirmation email to the customer.
* **Cancel Appointments:** Cancel appointments with a reason that is automatically included in the customer's cancellation notification.

### Notifications & Statuses
Automated email notifications are dispatched whenever a customer creates an appointment, or when an admin confirms or cancels one.

| Status | Description |
| :--- | :--- |
| `PENDING CONFIRMATION` | Initial state when a customer submits an appointment request. |
| `CONFIRMED` | Set when a branch admin approves the appointment. |
| `CANCELLED` | Set when either the customer or branch admin cancels the appointment. |

---

## Prerequisites & Setup Order

Before starting any of the core microservices, ensure your environment is configured and the foundational infrastructure, libraries, and configuration services are running in the following order:

### 1. System Prerequisites
* **Docker & Docker Compose:** Must be installed and running on your machine.

### 2. Infrastructure Initialization (Docker Compose)
Start the foundational infrastructure (databases, Kafka, etc.) first using the initialization compose file:
* **Docker Compose File:** [init/docker-compose.yaml](https://github.com/Menelis/appointment_system-auth-server/blob/main/init/docker-compose.yaml)

> **Note:** The HashiCorp Vault instance in this setup runs in development mode (root-dev-token) solely to verify that microservices can read required secrets from Vault. Because it is configured for development only, all stored Vault data is lost when the container stops. Do not use this configuration in production.

```bash
docker compose -f init/docker-compose.yaml up -d
```

> **Note:** Kafka Topics(dev-appointment-notifications,dev-appointment-notifications-dlt) are already created on the created kafka container for flowing system notifications.

### 3. Shared Libraries & Build Dependencies
If you are building the Java services from source (rather than pulling pre-built public images), clone and build/publish these dependencies to your local Maven repository (`mvn clean install`) or artifact registry first:
* **Shared Library:** [lib-appointment-system-shared](https://github.com/Menelis/lib-appointment-system-shared) ([README](https://github.com/Menelis/lib-appointment-system-shared/blob/main/ReadMe.md)) — Contains shared utilities and [Protobuf](https://protobuf.dev/) definitions used for inter-service communication.
* **Code Formatting & Checkstyle Rules:** [lib-java-code-format](https://github.com/Menelis/lib-java-code-format) ([README](https://github.com/Menelis/lib-java-code-format/blob/main/ReadME.md)) — Required by Maven build plugins for code style verification.


### 4. Centralized Configuration
Start the Config Server before booting the business microservices so they can fetch their environment properties:
* **Config Repository:** [appointment_system-config](https://github.com/Menelis/appointment_system-config) — Stores externalized configuration files for all services.
* **Config Server:** [appointment_system-config-server](https://github.com/Menelis/appointment_system-config-server) — Serves configuration properties from the config repository to each microservice at startup.

---

## Architecture

The system uses a **microservices architecture** with database-per-service isolation, allowing independent scaling, faster development cycles, and isolated deployments.

### Core Microservices
* **Auth Service** ([README](https://github.com/Menelis/appointment_system-auth-server/blob/main/README.md))
    * Handles user registration, login, access token issuance, and password recovery.
    * Decoupled by design so it can be swapped with an external Identity Provider such as [Keycloak](https://www.keycloak.org/).
* **Branch Service** ([README](https://github.com/Menelis/appointment_system-branch-service/blob/main/README.md))
    * Manages branch details and availability. Only admins can create or update branches.
* **Appointment Service** ([README](https://github.com/Menelis/appointment_system-appointment-service/blob/main/README.md))
    * Handles appointment scheduling, confirmations, and cancellations.
* **Notification Service** ([README](https://github.com/Menelis/appointment_system-notification-service))
    * Consumes events from [Apache Kafka](https://kafka.apache.org/) to dispatch transactional emails (account verification, password recovery, appointment creation, confirmations, and cancellations).

### Inter-Service Communication (gRPC)
Internal synchronous communication uses [gRPC](https://grpc.io/) over HTTP/2 with Protocol Buffers for low-latency, strongly typed binary serialization:
* **gRPC Client:** **Appointment Service** requests customer and branch details before publishing notification events.
* **gRPC Servers:** **Auth Service** (serves customer details) and **Branch Service** (serves branch details).

### Gateway & Frontend
* **API Gateway** ([README](https://github.com/Menelis/appointment_system-gateway/blob/main/README.md)) — Single entry point that routes client requests to the appropriate backend microservices.
* **Frontend UI** ([README](https://github.com/Menelis/appointment_system-ui/blob/main/README.md)) — Web interface allowing customers to register, log in, book appointments, and confirm that a booking has been created successfully. Authenticates against the Auth Service and communicates with backend services via the API Gateway.
---
Before starting all services, these are the global environment variables required to be set instead of setting in each service:

| Variable | Required | Example Value | Description |
| :--- | :---: | :--- | :--- |
| `SPRING_PROFILES_ACTIVE` | Yes | `default` | Active Spring profile(s) for the auth server. |
| `SPRING_CLOUD_CONFIG_LABEL` | Yes | `dev` | Git branch/label used by Spring Cloud Config Server to load the configuration. |
| `VAULT_TOKEN` | Yes | `root-dev-token` | Authentication dev token used to read secrets from HashiCorp Vault. |

---

## Running services(in order)
* Before running application please set these environments variables globally instead of each service:
  * Windows
    * `SET SPRING_PROFILES_ACTIVE=default`
    * `SET SPRING_CLOUD_CONFIG_LABEL=dev`
    * `SET VAULT_TOKEN=root-dev-token`
  * Linux
    * `export SPRING_PROFILES_ACTIVE=default`
    * `export SPRING_CLOUD_CONFIG_LABEL=dev`
    * `export VAULT_TOKEN=root-dev-token`
* Services in order(once docker containers are up and healthy)
  * [lib-java-code-format](https://github.com/Menelis/lib-java-code-format)
    * `mvn clean install`
  * [lib-appointment-system-shared](https://github.com/Menelis/lib-appointment-system-shared)
    * `mvn clean install`
  * [appointment_system-config-server](https://github.com/Menelis/appointment_system-config-server)
    * `mvn spring-boot:run`
  * [auth-server](https://github.com/Menelis/appointment_system-auth-server)
    * `mvn spring-boot:run`
  * [branch-service](https://github.com/Menelis/appointment_system-branch-service)
    * `mvn spring-boot:run`
  * [appointment-service](https://github.com/Menelis/appointment_system-appointment-service)
    * `mvn spring-boot:run`
  * [notification-service](https://github.com/Menelis/appointment_system-notification-service)
    * `mvn spring-boot:run`
  * [gateway](https://github.com/Menelis/appointment_system-gateway)
    * `mvn spring-boot:run`
  * [ui](https://github.com/Menelis/appointment_system-ui)
    * `ng serve`
## Architecture Diagram
![Appointment System](https://github.com/Menelis/appointment_system-auth-server/blob/main/diagram_v1.png)

## UI Preview
![Register and schedule an appointment](https://github.com/Menelis/appointment_system-auth-server/blob/main/Appointment%20-%20UI%20user2%20-%20v2.gif)

