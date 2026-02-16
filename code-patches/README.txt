========================================
  CODE PATCHES - NÁVOD
========================================

⚠️ DŮLEŽITÉ: Retry je OPT-IN!
Patch přidává retry mechanismus, ale pouze pro vybrané fronty (whitelist).
Ostatní fronty zůstanou BEZ retry mechanismu.

SOUBORY K ÚPRAVĚ:
-----------------

1. QueueProcessor-COMPLETE-OPT-IN.ts (✨ NOVÝ - vše v jednom!)
   → Patch pro: C:\Workspace\core\src\integration-engine\queueprocessors\QueueProcessor.ts
   → Co dělá:
     ✅ Přidává whitelist RETRY_ENABLED_QUEUES
     ✅ Automaticky nastavuje x-dead-letter-exchange při registerQueue()
     ✅ Přidává MAX_RETRIES logiku do catch bloku
     ✅ Opravuje bug: durable: false → true
   → Úpravy:
     - Přidat whitelist a helper metody (za řádek 23)
     - Nahradit registerQueue() metodu (řádky 126-150)
     - Nahradit catch blok (řádky 104-120)
   → ⚠️ JEDEN PATCH = KOMPLETNÍ ŘEŠENÍ!

2. ITopDownloadTaskRetry-demo-error.ts
   → Patch pro: C:\Workspace\waste-collection\src\integration-engine\workers\tasks\ITopDownloadTask.ts
   → Co dělá: Simuluje chybu pro testování retry
   → Úpravy:
     - Změnit queueName na "iTopDownloadTaskRetry" (řádek 15)
     - Nahradit execute() metodu (přidat simulaci chyby)

JAK APLIKOVAT:
--------------

KROK 1: Aplikuj QueueProcessor-COMPLETE-OPT-IN.ts
1. Otevři C:\Workspace\core\src\integration-engine\queueprocessors\QueueProcessor.ts ve VS Code
2. Otevři QueueProcessor-COMPLETE-OPT-IN.ts vedle
3. Následuj instrukce v patch souboru:
   - KROK 1: Přidej whitelist + helper metody (za řádek 23)
   - KROK 2: Nahraď registerQueue() (řádky 126-150)
   - KROK 3: Nahraď catch blok (řádky 104-120)
4. Ulož změny

KROK 2: Upravit whitelist (podle potřeby)
1. V QueueProcessor.ts najdi RETRY_ENABLED_QUEUES
2. Přidej/odeber fronty:
   private static readonly RETRY_ENABLED_QUEUES = [
       'dataplatform.wastecollection.iTopDownloadTaskRetry',
       'dataplatform.energetics.fetchVpalacXHoursData',  // Přidej další
   ];

KROK 3: Build & Test
1. Build core modul:
   cd C:\Workspace\core
   npm run build

2. Build waste-collection (pokud aplikuješ demo-error patch):
   cd C:\Workspace\waste-collection
   npm run build

3. Restartuj integration-engine:
   npm run dev

4. Zkontroluj logy:
   → Měl bys vidět: [RETRY] Enabled for queue: ...iTopDownloadTaskRetry
   → A: [RETRY] Disabled for queue: ... (pro ostatní fronty)

5. Zkontroluj RabbitMQ Management UI (http://localhost:15672):
   → Queue iTopDownloadTaskRetry by měla mít: x-dead-letter-exchange = dataplatform.retry
   → Ostatní queues NEMAJÍ x-dead-letter-exchange

TESTOVÁNÍ RETRY MECHANISMU:
---------------------------

1. Aplikuj ITopDownloadTaskRetry-demo-error.ts patch (simulace chyby)
2. Build waste-collection
3. Pošli test zprávu:
   bash /c/Workspace/rabbit-scripts/gitbash/3-send-test-message.sh
4. Sleduj flow v RabbitMQ UI:
   - Zpráva failne → nack → jde do dataplatform.retry.shared
   - Čeká 10s (TTL)
   - Vrací se do iTopDownloadTaskRetry (retry 1/3)
   - Po 3 failures → dataplatform.poison (DLQ)

PO TESTU:
---------

1. Odstraň simulovanou chybu z ITopDownloadTask.ts
2. (Volitelně) Zacommituj retry logiku v QueueProcessor.ts do feature branch
3. Nebo vrať původní kód

PŘIDÁNÍ DALŠÍ FRONTY S RETRY:
-----------------------------

Jednoduchý 2-step process:

STEP 1: Přidej do whitelistu
   private static readonly RETRY_ENABLED_QUEUES = [
       'dataplatform.wastecollection.iTopDownloadTaskRetry',
       'dataplatform.mojaNovyFronta',  // ← PŘIDEJ
   ];

STEP 2: Rebuild + restart
   cd C:\Workspace\core && npm run build
   npm run dev (integration-engine)

To je vše! DLX se nastaví automaticky při startu workeru.

TROUBLESHOOTING:
----------------

❓ Retry nefunguje?
   1. Zkontroluj že fronta má DLX: rabbitmqadmin list queues name arguments
   2. Zkontroluj že fronta je v RETRY_ENABLED_QUEUES whitelistu
   3. Zkontroluj logy: měl bys vidět [RETRY] Enabled pro frontu
   4. Zkontroluj že retry infrastructure je setup:
      bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh

❓ Zpráva zmizí místo retry?
   1. Fronta NENÍ v whitelistu → přidej ji do RETRY_ENABLED_QUEUES
   2. Retry infrastructure NENÍ setup → spusť 2-setup-retry.sh
   3. Worker není restartovaný → restart integration-engine

❓ Exchange není durable?
   1. Aplikoval jsi patch správně? (mělo změnit durable: false → true)
   2. Restart integration-engine (aby se re-asserted exchange)

❓ Chci změnit MAX_RETRIES?
   1. Nastav environment: export AMQP_MAX_RETRIES=5
   2. Nebo změň v kódu: const MAX_RETRIES = 5;
   3. Rebuild + restart

❓ Chci změnit TTL (10 sekund)?
   1. Smaž retry queue: rabbitmqadmin delete queue name=dataplatform.retry.shared
   2. Vytvoř znovu s novým TTL:
      rabbitmqadmin declare queue name=dataplatform.retry.shared durable=true \
        arguments='{"x-message-ttl":5000,"x-dead-letter-exchange":"dataplatform"}'
   3. Restart integration-engine

STARÉ PATCHE:
------------

Pokud potřebuješ staré verze patchů (před sloučením), jsou v:
   old/QueueProcessor-retry-patch.ts (původní bez opt-in)
   old/QueueProcessor-retry-patch-OPT-IN.ts (jen catch blok)
   old/QueueProcessor-registerQueue-OPT-IN.ts (jen registerQueue)

⚠️ NEDOPORUČUJE SE - použij raději QueueProcessor-COMPLETE-OPT-IN.ts!

KONFIGURACE:
-----------

MAX_RETRIES (default 3):
   export AMQP_MAX_RETRIES=5

TTL (default 10s):
   Změň při vytváření retry queue v 2-setup-retry.sh

Retry infrastructure:
   bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh

REFERENCE:
----------

- Kompletní guide (PDF): RABBIT-RETRY-GUIDE.html
- Jak přidat retry: JAK-PRIDAT-RETRY-PRO-DALSI-FRONTU.md
- RabbitMQ Management: http://localhost:15672
- RabbitMQ Plan: C:\Workspace\infrastructure\rabbitmq-retry-plan.md
