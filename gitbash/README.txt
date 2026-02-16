========================================
  GIT BASH SCRIPTY - NÁVOD
========================================

POUŽITÍ:
--------
Pro použití těchto skriptů v Git Bash na Windows:

1. Spusť:  bash /c/Workspace/rabbit-scripts/gitbash/1-download-rabbitmqadmin.sh
   → Stáhne rabbitmqadmin CLI tool

2. Spusť:  bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh
   → Vytvoří retry fronty v RabbitMQ

3. Uprav kód (viz ../code-patches/)
   → QueueProcessor.ts
   → ITopDownloadTaskRetry.ts

4. Restartuj integration-engine službu
   → Nebo spusť: npm start v /c/Workspace/integration-engine

5. Spusť:  bash /c/Workspace/rabbit-scripts/gitbash/3-send-test-message.sh
   → Pošle test zprávu

6. Sleduj:
   → http://localhost:15672/#/queues
   → Integration-engine logy

7. Po testu spusť:  bash /c/Workspace/rabbit-scripts/gitbash/4-cleanup.sh
   → Smaže test fronty

PREREKVIZITY:
-------------
- Git Bash nainstalovaný na Windows
- RabbitMQ běžící na localhost:15672 a localhost:5672
- Python nainstalovaný (pro rabbitmqadmin)
- curl (součást Git Bash)

POZNÁMKY:
---------
- Skripty musíš spouštět v uvedeném pořadí
- Před krokem 2 musí běžet RabbitMQ
- Před krokem 3 musí být upraven kód
- Cesty jsou v Git Bash formátu (/c/Workspace/ místo C:\Workspace\)
