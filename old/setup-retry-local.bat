@echo off
REM Setup retry infrastructure pro lokalni RabbitMQ (Windows verze)
REM Spust: C:\Workspace\setup-retry-local.bat

echo Setting up RabbitMQ retry infrastructure...
echo.

REM 1. Vytvor exchanges
echo Creating exchanges...
python C:\Workspace\rabbitmqadmin declare exchange name=dataplatform type=topic durable=true
python C:\Workspace\rabbitmqadmin declare exchange name=dataplatform.retry type=topic durable=true
python C:\Workspace\rabbitmqadmin declare exchange name=dataplatform.dlq type=topic durable=true

REM 2. Vytvor shared retry queue s 10s TTL
echo Creating retry queue (10s delay)...
python C:\Workspace\rabbitmqadmin declare queue name=dataplatform.retry.shared durable=true arguments="{\"x-message-ttl\":10000,\"x-dead-letter-exchange\":\"dataplatform\",\"x-queue-type\":\"quorum\"}"

REM 3. Bind retry queue
echo Binding retry queue...
python C:\Workspace\rabbitmqadmin declare binding source=dataplatform.retry destination=dataplatform.retry.shared routing_key="#"

REM 4. Vytvor poison DLQ
echo Creating poison DLQ...
python C:\Workspace\rabbitmqadmin declare queue name=dataplatform.poison durable=true arguments="{\"x-queue-type\":\"quorum\"}"
python C:\Workspace\rabbitmqadmin declare binding source=dataplatform.dlq destination=dataplatform.poison routing_key="#"

REM 5. Vytvor testovaci main queue pro iTopDownloadTask
echo Creating main queue with retry enabled...
python C:\Workspace\rabbitmqadmin declare queue name=dataplatform.wastecollection.iTopDownloadTask durable=true arguments="{\"x-queue-type\":\"quorum\",\"x-dead-letter-exchange\":\"dataplatform.retry\"}"

REM 6. Bind main queue
echo Binding main queue...
python C:\Workspace\rabbitmqadmin declare binding source=dataplatform destination=dataplatform.wastecollection.iTopDownloadTask routing_key="*.dataplatform.wastecollection.iTopDownloadTask"

echo.
echo Retry infrastructure ready!
echo Check queues: http://localhost:15672/#/queues
echo.
echo Queues created:
echo   - dataplatform.wastecollection.iTopDownloadTask (main queue with DLX)
echo   - dataplatform.retry.shared (10s TTL, returns to dataplatform)
echo   - dataplatform.poison (final DLQ)
pause
