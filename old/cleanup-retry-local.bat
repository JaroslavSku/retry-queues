@echo off
REM Cleanup retry infrastructure (Windows verze)
REM Spust: C:\Workspace\cleanup-retry-local.bat

echo Cleaning up retry infrastructure...

REM Delete queues
echo Deleting queues...
python C:\Workspace\rabbitmqadmin delete queue name=dataplatform.wastecollection.iTopDownloadTask 2>nul
python C:\Workspace\rabbitmqadmin delete queue name=dataplatform.retry.shared 2>nul
python C:\Workspace\rabbitmqadmin delete queue name=dataplatform.poison 2>nul

echo.
echo Note: Exchanges (dataplatform, dataplatform.retry, dataplatform.dlq) not deleted (might be in use)
echo.
echo Cleanup complete!
echo Verify: http://localhost:15672/#/queues
pause
