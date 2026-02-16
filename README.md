# 🐰 RabbitMQ Retry Queue - Lokální Prototyp

Skripty a patches pro testování retry front s RabbitMQ na lokále.

⚠️ **DŮLEŽITÉ:** Retry je **OPT-IN**! Nepřidává se automaticky pro všechny fronty - pouze pro vybrané (např. `iTopDownloadTaskRetry`).

## 📁 Struktura

```
rabbit-scripts/
├── windows/              # Windows Batch (.bat) skripty
│   ├── 1-download-rabbitmqadmin.bat
│   ├── 2-setup-retry.bat
│   ├── 3-send-test-message.bat
│   ├── 4-cleanup.bat
│   └── README.txt
│
├── gitbash/              # Git Bash (.sh) skripty pro Windows
│   ├── 1-download-rabbitmqadmin.sh
│   ├── 2-setup-retry.sh
│   ├── 3-send-test-message.sh
│   ├── 4-cleanup.sh
│   └── README.txt
│
├── code-patches/         # Patches pro core a waste-collection moduly
│   ├── QueueProcessor-retry-patch.ts
│   ├── ITopDownloadTaskRetry-demo-error.ts
│   └── README.txt
│
└── rabbitmqadmin          # (stáhne se automaticky skriptem 1-*)
```

## 🚀 Rychlý Start

### Pro Git Bash:
```bash
# 1. Stáhnout rabbitmqadmin
bash /c/Workspace/rabbit-scripts/gitbash/1-download-rabbitmqadmin.sh

# 2. Nastavit RabbitMQ
bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh

# 3. Upravit kód (viz code-patches/README.txt)

# 4. Build & restart integration-engine

# 5. Poslat test zprávu
bash /c/Workspace/rabbit-scripts/gitbash/3-send-test-message.sh

# 6. Sleduj http://localhost:15672/#/queues

# 7. Cleanup
bash /c/Workspace/rabbit-scripts/gitbash/4-cleanup.sh
```

### Pro Windows CMD/PowerShell:
```cmd
REM 1. Stáhnout rabbitmqadmin
C:\Workspace\rabbit-scripts\windows\1-download-rabbitmqadmin.bat

REM 2. Nastavit RabbitMQ
C:\Workspace\rabbit-scripts\windows\2-setup-retry.bat

REM 3. Upravit kód (viz code-patches\README.txt)

REM 4. Build & restart integration-engine

REM 5. Poslat test zprávu
C:\Workspace\rabbit-scripts\windows\3-send-test-message.bat

REM 6. Sleduj http://localhost:15672/#/queues

REM 7. Cleanup
C:\Workspace\rabbit-scripts\windows\4-cleanup.bat
```

## ℹ️ Důležité Info

### Spuštění Integration Engine
**NE**MUSÍŠ spouštět worker samostatně! Pokud už máš běžící `integration-engine` službu, stačí:
1. Upravit kód
2. Build změněné moduly
3. Restartovat integration-engine → automaticky zpracovává všechny fronty

### RabbitMQ v Docker/Rancher Desktop
✅ Funguje! Stačí když máš vystavené porty:
- `5672` - AMQP (queue communication)
- `15672` - Management UI

### CLI Instalace
`rabbitmqadmin` se **nestahuje zvlášť** - stáhne se automaticky z:
```
http://localhost:15672/cli/rabbitmqadmin
```
Je to Python skript, žádná instalace není potřeba.

## 🎯 Co Testujeme

1. **Retry mechanismus**: DLX (Dead Letter Exchange) + TTL
2. **MAX_RETRIES**: Po 3 pokusech → DLQ (poison queue)
3. **Quorum queues**: S retry podporou
4. **Broker-driven retry**: Žádný extra worker
5. **OPT-IN approach**: Pouze vybrané fronty mají retry (ne všechny!)

## 📊 Očekávaný Flow

```
Message
  ↓
[dataplatform.wastecollection.iTopDownloadTaskRetry]
  ↓ (fail → nack)
[dataplatform.retry.shared] (wait 10s)
  ↓ (TTL expired)
[dataplatform.wastecollection.iTopDownloadTaskRetry] (retry 1/3)
  ↓ (fail → nack)
[dataplatform.retry.shared] (wait 10s)
  ↓
... (retry 2/3, 3/3) ...
  ↓ (max retries reached)
[dataplatform.poison] ☠️ (final DLQ)
```

## 🧹 Cleanup

Po testu:
1. Spusť cleanup skript (`4-cleanup.*`)
2. Odstraň simulovanou chybu z `ITopDownloadTask.ts`
3. (Volitelně) Zacommitni retry logiku do feature branch

## 📚 Reference

- Plan: `C:\Workspace\infrastructure\rabbitmq-retry-plan.md`
- **HTML Guide (export do PDF):** `RABBIT-RETRY-GUIDE.html`
- **Jak přidat retry pro další frontu:** `JAK-PRIDAT-RETRY-PRO-DALSI-FRONTU.md`
- RabbitMQ Management: http://localhost:15672
