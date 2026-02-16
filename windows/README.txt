========================================
  WINDOWS BATCH SCRIPTY - NÁVOD
========================================

POUŽITÍ:
--------
Pro použití těchto skriptů na Windows (CMD / PowerShell):

1. Spusť:  1-download-rabbitmqadmin.bat
   → Stáhne rabbitmqadmin CLI tool

2. Spusť:  2-setup-retry.bat
   → Vytvoří retry fronty v RabbitMQ

3. Uprav kód (viz ../code-patches/)
   → QueueProcessor.ts
   → ITopDownloadTaskRetry.ts

4. Restartuj integration-engine službu
   → Nebo spusť: npm start v C:\Workspace\integration-engine

5. Spusť:  3-send-test-message.bat
   → Pošle test zprávu

6. Sleduj:
   → http://localhost:15672/#/queues
   → Integration-engine logy

7. Po testu spusť:  4-cleanup.bat
   → Smaže test fronty

PREREKVIZITY:
-------------
- RabbitMQ běžící na localhost:15672 a localhost:5672
- Python nainstalovaný (pro rabbitmqadmin)
- curl (pro stažení rabbitmqadmin)

POZNÁMKY:
---------
- Skripty musíš spouštět v uvedeném pořadí
- Před krokem 2 musí běžet RabbitMQ
- Před krokem 3 musí být upraven kód
