@echo off
REM Poslat testovaci zpravu do retry fronty (Windows verze)
REM Spust: C:\Workspace\test-retry-send-message.bat

echo Sending test message to iTopDownloadTask queue...

python C:\Workspace\rabbitmqadmin publish exchange=dataplatform routing_key="cron.dataplatform.wastecollection.iTopDownloadTask" payload="{\"test\":\"retry-demo\",\"timestamp\":%time%}" properties="{\"delivery_mode\":2,\"content_type\":\"application/json\"}"

echo.
echo Message sent!
echo Watch queues: http://localhost:15672/#/queues
echo.
echo Expected flow:
echo   1. Message arrives in dataplatform.wastecollection.iTopDownloadTask
echo   2. Worker fails -^> nack -^> message goes to dataplatform.retry.shared
echo   3. After 10s -^> message returns to main queue (retry 1/3)
echo   4. Repeat until max retries (3)
echo   5. Final failure -^> message goes to dataplatform.poison
pause
