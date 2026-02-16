# 📊 POROVNÁNÍ: Shell Script vs Node.js vs Váš Kód

## 🔄 Jak Se to Dělá v Jednotlivých Místech:

### 1️⃣ SHELL SCRIPT (`2-setup-retry.sh`)
```bash
ADMIN="python /c/Workspace/rabbit-scripts/rabbitmqadmin"

# Vytvoř exchange
$ADMIN declare exchange name=dataplatform type=topic durable=true

# Vytvoř queue se TTL
$ADMIN declare queue name=dataplatform.retry.shared durable=true \
  arguments='{"x-message-ttl":10000,"x-dead-letter-exchange":"dataplatform"}'

# Bind queue
$ADMIN declare binding source=dataplatform.retry destination=dataplatform.retry.shared routing_key="#"
```

**Výhody:**
- ✅ Jednoduché
- ✅ Lze spustit odkudkoliv
- ✅ Nemusíš znát Node.js

**Nevýhody:**
- ❌ Ruční (je potřeba klik na button)
- ❌ Závisí na Python + rabbitmqadmin CLI
- ❌ Pomalé (HTTP volání přes CLI)

---

### 2️⃣ NODE.JS PROGRAMATICKY (`setup-retry-infrastructure.js`)
```javascript
const amqplib = require('amqplib');
const connection = await amqplib.connect('amqp://guest:guest@localhost:5672');
const channel = await connection.createChannel();

// Vytvoř exchange
await channel.assertExchange('dataplatform', 'topic', {
    durable: true
});

// Vytvoř queue se TTL
await channel.assertQueue('dataplatform.retry.shared', {
    durable: true,
    arguments: {
        'x-message-ttl': 10000,
        'x-dead-letter-exchange': 'dataplatform',
        'x-queue-type': 'quorum'
    }
});

// Bind queue
await channel.bindQueue('dataplatform.retry.shared', 'dataplatform.retry', '#');
```

**Výhody:**
- ✅ Automatické (spustit jednou a hotovo)
- ✅ Bez CLI závislostí
- ✅ Rychlé (přímá AMQP spojení)
- ✅ Lze integrovat do app startu

**Nevýhody:**
- ❌ Musíš znát Node.js
- ❌ Potřebuješ nainstalované dependence (amqplib)

---

### 3️⃣ VÁadmission KÓD (QueueProcessor.ts)
```typescript
// Říci worker.ts:
export class QueueProcessor {
    protected async registerQueue = (...) => {
        // Vytvoř exchange
        await this.channel.assertExchange(config.RABBIT_EXCHANGE_NAME, "topic", {
            durable: false,  // ← UPOZORNĚNÍ: Je false!
            alternateExchange: AlternateExchangeCreator.getAltExchangeName(...),
        });

        // Vytvoř queue
        const q = await this.channel.assertQueue(name, {
            arguments: { "x-queue-type": "quorum" },
            durable: true,
            ...queueOptions,  // ← Zde se přidávají vlastní args (TTL, DLX)
        });

        // Bind queue
        await this.channel.bindQueue(q.queue, config.RABBIT_EXCHANGE_NAME, key);
    }
}
```

**Výhody:**
- ✅ Automatické (při startu workeru)
- ✅ Integrováno v kódu
- ✅ Dynamické (na základě config)

**Nevýhody:**
- ❌ Dělá se pokaždé když worker startuje (zbytečné)
- ❌ `durable=false` na exchange = PROBLÉM! 🚨

---

## 📋 TABULKA POROVNÁNÍ

| Vlastnost | Shell Script | Node.js Script | Váš QueueProcessor |
|-----------|-------------|-----------------|-------------------|
| **Čas spuštění** | ~2 sec (CLI overhead) | ~1 sec (přímá AMQP) | <100ms (je to async) |
| **Automatické** | ❌ Ne | ✅ Ano | ✅ Ano |
| **Integrované v app** | ❌ Ne | ⚠️ Lze | ✅ Ano |
| **Jednoduché** | ✅ Ano | ⚠️ Středně | ❌ Komplexní |
| **Přenositelné** | ✅ Ano | ✅ Ano | ❌ Jen pro workery |
| **Spouští se pokaždé** | ❌ Ne (idempotent) | ❌ Ne (idempotent) | ✅ Ano (zbytečně) |

---

## 🎯 CO DOPORUČUJU:

### Pro TESTOVÁNÍ (tvůj případ):
**Shell script (`2-setup-retry.sh`)**
- Jednoduché
- Vidíš co se děje step by step
- Stačí jednoho na začátku testu

### Pro PRODUKCI:
**Node.js script (`setup-retry-infrastructure.js`)**
- Spusť jednoho pro setup v nové environment
- Nebo vlož do startup scriptu

### U VÁS V KÓDU (QueueProcessor.ts):
**Míchané:**
- assertExchange/Queue dělají se pokaždé (zbytečné, ale idempotent)
- Měli byste to postavit na retry queue argumentech v queueOptions
- `durable=false` na exchange je **BUG** - mělo by být `true`!

---

## ⚠️ UPOZORNĚNÍ NA BUG V KÓDU

V `QueueProcessor.ts` řádka 135:
```typescript
await this.channel.assertExchange(config.RABBIT_EXCHANGE_NAME, "topic", {
    durable: false,  // ❌ ŠPATNĚ! Mělo by být true!
```

**Problém:**
- Exchange by měl být `durable=true` (přežít restart RabbitMQ)
- V tvojím scriptu je to správně
- V kódu je to špatně!

**Doporučení:**
- Změň na `durable: true`
- Exchange by měl být resistent vůči výpadkům

---

## 🚀 KDY CO SPUSTIT:

```
1. JEDNOHO NA ZAČÁTKU (setup):
   bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh
   Nebo: node /c/Workspace/rabbit-scripts/setup-retry-infrastructure.js

2. POKAŽDÉ KDY STARTUJE WORKER (automaticky):
   npm run dev  (v integration-engine - to dělá váš QueueProcessor)
   - Zkontroluje že queues existují
   - Bindy queue na exchange
   - Pokud queue existuje, nic se nestane (idempotent)

3. NA KONCI (cleanup):
   bash /c/Workspace/rabbit-scripts/gitbash/4-cleanup.sh
```

---

## 📚 SHRNUTÍ

| Co | Jak | Kdy |
|----|-----|-----|
| **Definovat infrastrukturu** | rabbitmqadmin CLI skript | Jednooff na začátku |
| **Assertovat queues v kódu** | channel.assertQueue() v Node.js | Pokaždé při startu workeru |
| **Bindovat queues** | channel.bindQueue() v Node.js | Pokaždé při startu workeru |
| **Konfigurovat retry** | Via arguments (TTL, DLX) | V queueOptions při assertu |

**Ideální setup:**
1. ✅ Infrastruktura (exchange, queue, binding) = jednooff přes CLI skript
2. ✅ Asserts v kódu = idempotent, bezpečné, automatické
3. ✅ Retry config = via arguments v assertu
