@echo off
REM Spust integration-engine worker lokalne s retry konfiguraci (Windows verze)
REM Spust: C:\Workspace\start-worker-local.bat

echo Starting integration-engine worker with retry config...
echo.
echo Environment:
echo   AMQP_MAX_RETRIES=3
echo   RABBIT_EXCHANGE_NAME=dataplatform
echo   RABBIT_HOST=localhost
echo   LOG_LEVEL=verbose
echo.

cd C:\Workspace\integration-engine

set AMQP_MAX_RETRIES=3
set RABBIT_EXCHANGE_NAME=dataplatform
set RABBIT_HOST=localhost
set RABBIT_PORT=5672
set RABBIT_USERNAME=guest
set RABBIT_PASSWORD=guest
set LOG_LEVEL=verbose

REM Pokud mas built project:
npm start

REM Nebo dev mode:
REM npm run dev
