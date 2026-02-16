@echo off
REM Cleanup retry infrastructure (Windows verze)
REM Spust: C:\Workspace\rabbit-scripts\windows\4-cleanup.bat

echo ========================================
echo  KROK 4: Cleanup - Smazat Testovaci Fronty
echo ========================================
echo.

set ADMIN=python C:\Workspace\rabbit-scripts\rabbitmqadmin

echo Mazani test front...
%ADMIN% delete queue name=dataplatform.wastecollection.iTopDownloadTaskRetry 2>nul
%ADMIN% delete queue name=dataplatform.retry.shared 2>nul
%ADMIN% delete queue name=dataplatform.poison 2>nul

echo.
echo [INFO] Exchanges (dataplatform, dataplatform.retry, dataplatform.dlq)
echo        NEBYLY smazany (mohou byt pouzivane jinymi frontami)
echo.
echo [OK] Cleanup dokoncen!
echo.
echo Zkontroluj: http://localhost:15672/#/queues
echo.
pause
