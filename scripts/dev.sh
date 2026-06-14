#!/usr/bin/env bash
# dev: start all services in development mode
docker compose -f infra/docker-compose.yml up -d
cd services/api-gateway && npm run dev &
cd services/complaint-service && npm run dev &
cd services/notification-service && npm run dev &
cd services/user-service && npm run dev &
cd services/file-service && npm run dev &
wait
