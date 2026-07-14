FROM maven:3.9.11-eclipse-temurin-21 AS build

WORKDIR /workspace
COPY backend/pom.xml backend/pom.xml
COPY backend/src backend/src
COPY frontend frontend
RUN mvn -f backend/pom.xml --batch-mode -DskipTests package

FROM eclipse-temurin:21-jre-alpine

WORKDIR /app
RUN addgroup -S inboxpilot && adduser -S inboxpilot -G inboxpilot
COPY --from=build /workspace/backend/target/inboxpilot-backend-0.1.0-phase1.jar app.jar
USER inboxpilot
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
