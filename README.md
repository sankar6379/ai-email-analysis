# InboxPilot AI — HTML/CSS/JavaScript + MySQL Edition

AI email assistant with Gmail OAuth, email synchronization, priority sorting,
summaries, dashboard statistics, job tracking, notifications and analytics.

## Technology

- Frontend: plain HTML5, CSS3 and JavaScript with no frontend framework or npm
- Backend: Java 21 and Spring Boot
- Database: MySQL 8+ only
- Schema: Flyway MySQL migrations

Spring Boot serves both the API and frontend at `http://localhost:8080`.

## 1. Create the MySQL database

Run these statements as a MySQL administrator:

```sql
CREATE DATABASE inboxpilot CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'inboxpilot'@'localhost' IDENTIFIED BY 'inboxpilot_dev_password';
GRANT ALL PRIVILEGES ON inboxpilot.* TO 'inboxpilot'@'localhost';
FLUSH PRIVILEGES;
```

Alternatively, if Docker works on your computer:

```powershell
docker compose up -d
```

## 2. Start the application

Open PowerShell in the `backend` folder. For real Gmail access, load your Google
OAuth credentials into that PowerShell window:

```powershell
$env:GOOGLE_CLIENT_ID = Read-Host "Google Client ID"
$secureSecret = Read-Host "Google Client Secret" -AsSecureString
$env:GOOGLE_CLIENT_SECRET = (New-Object System.Net.NetworkCredential("", $secureSecret)).Password
mvn spring-boot:run
```

Open `http://localhost:8080`. There is no separate frontend command and npm is
not required.

## Configuration variables

- `DB_URL` (default: `jdbc:mysql://localhost:3306/inboxpilot` with safe options)
- `DB_USERNAME` (default: `inboxpilot`)
- `DB_PASSWORD` (default: `inboxpilot_dev_password`)
- `GOOGLE_CLIENT_ID`
- `GOOGLE_CLIENT_SECRET`
- `FRONTEND_URL` (default: `http://localhost:8080`)

The local Google OAuth callback remains:
`http://localhost:8080/api/auth/google/callback`

## Project layout

```text
frontend/
  index.html
  styles.css
  app.js
backend/
  pom.xml
  src/main/java/
  src/main/resources/db/migration/
docker-compose.yml
```

Data from earlier database editions is not automatically copied into MySQL.
