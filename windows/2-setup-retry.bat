@echo off
REM Setup retry infrastructure pro RabbitMQ (Windows verze)
REM Spust: C:\Workspace\rabbit-scripts\windows\2-setup-retry.bat

echo ========================================
echo  KROK 2: Nastavit RabbitMQ Retry Fronty
echo ========================================
echo.

set ADMIN=python C:\Workspace\rabbit-scripts\rabbitmqadmin

REM 1. Vytvor exchanges
echo [1/6] Vytvarim exchanges...
%ADMIN% declare exchange name=dataplatform type=topic durable=true
%ADMIN% declare exchange name=dataplatform.retry type=topic durable=true
%ADMIN% declare exchange name=dataplatform.dlq type=topic durable=true

REM 2. Vytvor shared retry queue s 10s TTL
echo [2/6] Vytvarim retry queue (10s delay)...
%ADMIN% declare queue name=dataplatform.retry.shared durable=true arguments="{\"x-message-ttl\":10000,\"x-dead-letter-exchange\":\"dataplatform\",\"x-queue-type\":\"quorum\"}"

REM 3. Bind retry queue
echo [3/6] Binduju retry queue...
%ADMIN% declare binding source=dataplatform.retry destination=dataplatform.retry.shared routing_key="#"

REM 4. Vytvor poison DLQ
echo [4/6] Vytvarim poison DLQ...
%ADMIN% declare queue name=dataplatform.poison durable=true arguments="{\"x-queue-type\":\"quorum\"}"
%ADMIN% declare binding source=dataplatform.dlq destination=dataplatform.poison routing_key="#"

REM 5. Vytvor testovaci main queue pro iTopDownloadTaskRetry
echo [5/6] Vytvarim main queue s retry enabled...
%ADMIN% declare queue name=dataplatform.wastecollection.iTopDownloadTaskRetry durable=true arguments="{\"x-queue-type\":\"quorum\",\"x-dead-letter-exchange\":\"dataplatform.retry\"}"

REM 6. Bind main queue
echo [6/6] Binduju main queue...
%ADMIN% declare binding source=dataplatform destination=dataplatform.wastecollection.iTopDownloadTaskRetry routing_key="*.dataplatform.wastecollection.iTopDownloadTaskRetry"

echo.
echo ========================================
echo [OK] Retry infrastructure ready!
echo ========================================
echo.
echo Vytvorene fronty:
echo   - dataplatform.wastecollection.iTopDownloadTaskRetry (main queue s DLX)
echo   - dataplatform.retry.shared (10s TTL, vraci do dataplatform)
echo   - dataplatform.poison (final DLQ)
echo.
echo Zkontroluj: http://localhost:15672/#/queues
echo.
pause
