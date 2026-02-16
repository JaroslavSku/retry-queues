# 🔧 Jak Přidat Retry Pro Další Frontu

⚠️ **DŮLEŽITÉ:** Retry je OPT-IN! Nepřidává se automaticky pro všechny fronty.

⚠️ **PREREQUISITE:** Před přidáním retry pro JAKOUKOLIV frontu **MUSÍ** být spuštěn setup script:
```bash
bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh
```
Tento script vytvoří retry infrastrukturu (`dataplatform.retry.shared` queue + bindings). **BEZ TOHO RETRY NEFUNGUJE!**

---

## 🎯 Kdy Přidat Retry?

### ✅ ANO - Přidej Retry Pro:
- **External API calls** (může být dočasně nedostupné)
- **DB operations** (timeout, connection pool exhausted)
- **Network requests** (transient failures)
- **File operations** (temporary locks)

**Příklady:**
- `iTopDownloadTaskRetry` - stahuje z externího API
- `fetchVpalacXHoursData` - energetika API
- `saveIptOictParkingData` - DB může být přetížená

### ❌ NE - NEPOUŽÍVEJ Retry Pro:
- **Email notifications** (duplicity!)
- **Payment processing** (double charge!)
- **Report generation** (jednorazové)
- **Idempotent cleanup jobs** (není potřeba)

---

## 📋 Checklist: Přidání Retry Pro Novou Frontu

### KROK 0: Setup Retry Infrastructure (FIRST TIME!)
```bash
bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh

# Verify:
python /c/Workspace/rabbit-scripts/rabbitmqadmin list queues | grep retry.shared
# Expected: dataplatform.retry.shared
```

**⚠️ Tento krok se dělá JEDNOU pro celé prostředí!** Pokud už byl spuštěn, přeskoč na KROK 1.

### KROK 1: Rozhodnutí
```
Je operace idempotentní? (můžu ji spustit vícekrát)
  ↓ ANO
Je failure pravděpodobně transient? (API timeout, DB connection)
  ↓ ANO
Může se to само opravit za 10 sekund?
  ↓ ANO
  → ✅ PŘIDEJ RETRY
```

### KROK 2: Vytvoř Queue S DLX

**Option A: Přes rabbitmqadmin (CLI)**
```bash
ADMIN="python /c/Workspace/rabbit-scripts/rabbitmqadmin"

# Vytvoř queue S retry
$ADMIN declare queue name=dataplatform.mojaNovyFronta durable=true \
  arguments='{"x-queue-type":"quorum","x-dead-letter-exchange":"dataplatform.retry"}'
                                        ↑ KLÍČOVÉ: tento argument přidá retry

# Binduj queue
$ADMIN declare binding source=dataplatform \
  destination=dataplatform.mojaNovyFronta \
  routing_key="*.dataplatform.mojaNovyFronta"
```

**Option B: Přes Node.js (programaticky)**
```javascript
await channel.assertQueue('dataplatform.mojaNovyFronta', {
    durable: true,
    arguments: {
        'x-queue-type': 'quorum',
        'x-dead-letter-exchange': 'dataplatform.retry',  // ← KLÍČOVÉ!
    },
});

await channel.bindQueue(
    'dataplatform.mojaNovyFronta',
    'dataplatform',
    '*.dataplatform.mojaNovyFronta'
);
```

### KROK 3: Upravit Worker Kód (Optional)

Pokud máš centralized `QueueProcessor`, přidej frontu do whitelistu:

```typescript
// QueueProcessor.ts
protected async registerQueue = (name: string, ...) => {
    const queueOptions: any = {
        durable: true,
        arguments: { "x-queue-type": "quorum" }
    };

    // Whitelist queues s retry
    const RETRY_ENABLED_QUEUES = [
        'dataplatform.wastecollection.iTopDownloadTaskRetry',
        'dataplatform.energetics.fetchVpalacXHoursData',
        'dataplatform.mojaNovyFronta',  // ← PŘIDEJ SEM
    ];

    if (RETRY_ENABLED_QUEUES.includes(name)) {
        queueOptions.arguments['x-dead-letter-exchange'] = 'dataplatform.retry';
        console.log(`✓ Retry ENABLED for queue: ${name}`);
    }

    const q = await this.channel.assertQueue(name, queueOptions);
    // ...
};
```

### KROK 4: Testování

```bash
# 1. Zkontroluj že fronta má DLX
python rabbitmqadmin list queues name arguments

# Output by měl obsahovat:
# dataplatform.mojaNovyFronta | {..., "x-dead-letter-exchange":"dataplatform.retry", ...}

# 2. Pošli test zprávu
python rabbitmqadmin publish \
  exchange=dataplatform \
  routing_key="test.dataplatform.mojaNovyFronta" \
  payload='{"test":"data"}'

# 3. Simuluj failure v kódu (throw error)

# 4. Sleduj fronty:
# http://localhost:15672/#/queues
# Zpráva by měla:
#   1. Failure v mojaNovyFronta → nack
#   2. Jít do dataplatform.retry.shared (wait 10s)
#   3. Vrátit se do mojaNovyFronta (retry)
#   4. Po 3 failures → dataplatform.poison
```

---

## 📝 Příklad: Přidat Retry Pro `fetchWeatherData`

### 1. Vytvoř Queue
```bash
ADMIN="python /c/Workspace/rabbit-scripts/rabbitmqadmin"

$ADMIN declare queue name=dataplatform.weather.fetchWeatherData durable=true \
  arguments='{"x-queue-type":"quorum","x-dead-letter-exchange":"dataplatform.retry"}'

$ADMIN declare binding source=dataplatform \
  destination=dataplatform.weather.fetchWeatherData \
  routing_key="*.dataplatform.weather.fetchWeatherData"
```

### 2. Upravit Whitelist (optional)
```typescript
const RETRY_ENABLED_QUEUES = [
    'dataplatform.wastecollection.iTopDownloadTaskRetry',
    'dataplatform.weather.fetchWeatherData',  // ← PŘIDÁNO
];
```

### 3. Test
```bash
# Poslat zprávu
python rabbitmqadmin publish \
  exchange=dataplatform \
  routing_key="cron.dataplatform.weather.fetchWeatherData" \
  payload='{"date":"2026-02-15"}'

# Zkontroluj Management UI:
# http://localhost:15672/#/queues
```

---

## 🚫 Jak ODSTRANIT Retry Z Fronty

Pokud fronta už existuje a chceš odstranit retry:

```bash
# 1. Smazat existující queue
$ADMIN delete queue name=dataplatform.mojaNovyFronta

# 2. Vytvořit znovu BEZ DLX
$ADMIN declare queue name=dataplatform.mojaNovyFronta durable=true \
  arguments='{"x-queue-type":"quorum"}'
  # ↑ Žádný x-dead-letter-exchange!

# 3. Bindovat zpátky
$ADMIN declare binding source=dataplatform \
  destination=dataplatform.mojaNovyFronta \
  routing_key="*.dataplatform.mojaNovyFronta"
```

---

## 📚 Reference

- **Hlavní plan:** `C:\Workspace\infrastructure\rabbitmq-retry-plan.md`
- **Setup script:** `C:\Workspace\rabbit-scripts\gitbash\2-setup-retry.sh`
- **HTML guide:** `C:\Workspace\rabbit-scripts\RABBIT-RETRY-GUIDE.html`
- **RabbitMQ Management:** http://localhost:15672

---

## ❓ FAQ

**Q: Můžu změnit TTL (10 sekund) pro specifickou frontu?**
A: Ne přímo. TTL je globální pro `dataplatform.retry.shared`. Pokud potřebuješ jiný TTL, vytvoř separátní retry queue (např. `dataplatform.retry.fast` s TTL 5s).

**Q: Co když chci 5 retries místo 3?**
A: Změň `MAX_RETRIES` v `QueueProcessor.ts` catch bloku:
```typescript
const MAX_RETRIES = 5;  // default 3
```

**Q: Musím restartovat RabbitMQ po přidání retry?**
A: Ne! Asserty jsou idempotentní. Stačí spustit CLI příkaz nebo restart workeru.

**Q: Jak vidím kolik retries už měla zpráva?**
A: V Management UI → Queue → Get messages → Headers → `x-death` array:
```json
{
  "x-death": [
    {"count": 2, "exchange": "dataplatform.retry", ...}
  ]
}
```
