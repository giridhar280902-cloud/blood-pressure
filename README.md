# Pressure Point

A server-rendered blood pressure guide built with Java 17, Spring Boot, and Thymeleaf. It accepts systolic and diastolic readings, validates them on the server, and shows a color-coded visual range. Readings are not persisted.

## Run locally

Install Java 17 and Maven, then run:

```sh
mvn spring-boot:run
```

Open <http://localhost:8080>.

To build and test:

```sh
mvn test
mvn package
java -jar target/blood-pressure.jar
```

The app listens on the `PORT` environment variable when set, and otherwise uses port `8080`.

## Deploy to Azure App Service

1. Create an App Service using the **Java 17** runtime stack and **Java SE** (Linux).
2. Build the deployable JAR with `mvn package`.
3. Deploy `target/blood-pressure.jar` to the App Service as a JAR. For example, with Azure CLI:

   ```sh
   az webapp deploy \
     --resource-group <resource-group> \
     --name <app-name> \
     --src-path target/blood-pressure.jar \
     --type jar
   ```

The Spring Boot server binds to the port supplied by Azure through `PORT`; no database or frontend build step is required.

## Reading guide

The displayed adult ranges are a general guide, not a diagnosis. The app highlights very high readings and advises seeking emergency care for serious symptoms. Individual medical advice should come from a healthcare professional.
