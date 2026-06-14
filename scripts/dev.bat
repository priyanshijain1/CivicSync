@echo off
REM dev.bat: start all services in development mode
start "docker" cmd /c "docker compose -f infra/docker-compose.yml up -d"
timeout /t 5
start "api-gateway" cmd /c "cd services\api-gateway && npm run dev"
start "complaint" cmd /c "cd services\complaint-service && npm run dev"
start "notification" cmd /c "cd services\notification-service && npm run dev"
start "user" cmd /c "cd services\user-service && npm run dev"
start "file" cmd /c "cd services\file-service && npm run dev"
echo All services started.
