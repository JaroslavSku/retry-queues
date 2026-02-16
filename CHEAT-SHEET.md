# 🎯 CHEAT SHEET - Retry Infrastructure

## Soubor `2-setup-retry.sh` - Řádek Po Řádku

```bash
ADMIN="python /c/Workspace/rabbit-scripts/rabbitmqadmin"
# ↑ Jen zkratka - všechny příkazy budou začínat s $ADMIN
```

### EXCHANGES (3 kusy)
```bash
$ADMIN declare exchange name=dataplatform type=topic durable=true
# → Vytvoří EXCHANGE "dataplatform" (hlavní)
#   type=topic   = publikuj-přihlašuj (ne direct routing)
#   durable=true = přežije restart RabbitMQ

$ADMIN declare exchange name=dataplatform.retry type=topic durable=true
# → Retry exchange (sem jdou failed messages na chvíli)

$ADMIN declare exchange name=dataplatform.dlq type=topic durable=true
# → Dead Letter exchange (sem jdou messages co selhaly všechny retry)
```

### RETRY QUEUE (s TTL)
```bash
$ADMIN declare queue name=dataplatform.retry.shared durable=true \
  arguments='{"x-message-ttl":10000,"x-dead-letter-exchange":"dataplatform"}'

# Vytvoří QUEUE jménem "dataplatform.retry.shared"
# Parametry:
#   x-message-ttl: 10000
#     ↑ TTL = Time To Live = 10 sekund
#     Zpráva se v queue čeká 10 sekund, pak se smaže
#   x-dead-letter-exchange: "dataplatform"
#     ↑ Když TTL vyexpiruje, zpráva jde do tohoto exchange (dataplatform)
#     = Vrací se do původní fronty
#   x-queue-type: "quorum"
#     ↑ Quorum queue = distribuovaný, tolerance k výpadkům
```

### BINDINGS (propojení)
```bash
$ADMIN declare binding source=dataplatform.retry destination=dataplatform.retry.shared routing_key="#"
# → Binding = propojení Exchange → Queue
#   source=dataplatform.retry      = Které exchange
#   destination=dataplatform.retry.shared = Do které queue
#   routing_key="#"                = Všechny zprávy (# = wildcard)
```

### MAIN QUEUE (s DLX)
```bash
$ADMIN declare queue name=dataplatform.wastecollection.iTopDownloadTaskRetry \
  arguments='{"x-queue-type":"quorum","x-dead-letter-exchange":"dataplatform.retry"}'

# Vytvoří hlavní QUEUE
# Parametry:
#   x-dead-letter-exchange: "dataplatform.retry"
#     ↑ KLÍČOVÉ! Když se zpráva nackuje (fail), jde sem
#     = Vede do retry exchange
```

---

## 🔄 FLOW - Co Se Stane Se Zprávou

```
1. Zpráva přijde do:
   dataplatform.wastecollection.iTopDownloadTaskRetry
   (main queue)

2. Integration-engine ji zpracuje:
   - Výsledek: ✅ SUCCESS → ack (done)
   - Výsledek: ❌ FAILURE → nack (reject)

3. Pokud nack:
   Zpráva jde do:
   dataplatform.retry.shared
   (retry queue, má DLX zaregistrovaný)

4. V retry queue čeká:
   10 sekund (x-message-ttl: 10000)
   Pak se automaticky smaže? NE!

5. Když TTL vyexpiruje:
   Zpráva se pošle do:
   dataplatform exchange (x-dead-letter-exchange)

6. Zpráva se znovu binduje podle routing key:
   → Vrací se do:
   dataplatform.wastecollection.iTopDownloadTaskRetry
   (zpátky do main queue)

7. Integration-engine ji znovu zpracuje:
   - Počítá retry count (z x-death header)
   - Pokud retry < MAX_RETRIES (3):
     → nack → zpátky do retry queue
   - Pokud retry >= MAX_RETRIES:
     → ack + publish do dataplatform.dlq
     → jde do dataplatform.poison (final DLQ)
```

---

## 📌 VÝSTUP V LOGU

```
[1/6] Creating exchanges...           # 3 exchanges
[2/6] Creating retry queue (10s)...   # retry.shared
[3/6] Binding retry queue...          # retry.shared → dataplatform.retry
[4/6] Creating poison DLQ...          # poison queue
[5/6] Creating main queue...          # iTopDownloadTaskRetry (s DLX)
[6/6] Binding main queue...           # iTopDownloadTaskRetry → dataplatform

✓ Retry infrastructure ready!
```

---

## 🆚 SHELL vs NODE.JS vs KÓD

| Krok | Shell Script | Node.js Script | Váš Kód (QueueProcessor) |
|------|-------------|-----------------|------------------------|
| 1. Exchanges | `declare exchange` | `assertExchange()` | `assertExchange()` |
| 2. Retry Queue | `declare queue` + `arguments` | `assertQueue()` | Vůbec ne! |
| 3. Bindings | `declare binding` | `bindQueue()` | `bindQueue()` |
| 4. Main Queue | `declare queue` + DLX | `assertQueue()` + arguments | `assertQueue()` |
| 5. Idempotent | ✅ Ano | ✅ Ano | ✅ Ano |
| 6. Automatické | ❌ Ne | ✅ Ano | ✅ Ano |

---

## 🚀 SPUSTIT NODE.JS VERZI

```bash
# Instalovat amqplib (pokud nemáš)
npm install amqplib

# Spustit setup script
node /c/Workspace/rabbit-scripts/setup-retry-infrastructure.js

# Nebo s custom RabbitMQ URL:
RABBIT_URL="amqp://guest:guest@localhost:5672" \
  node /c/Workspace/rabbit-scripts/setup-retry-infrastructure.js
```

---

## ❌ BUG V KÓDU

V `QueueProcessor.ts` řádka 135:
```typescript
await this.channel.assertExchange(config.RABBIT_EXCHANGE_NAME, "topic", {
    durable: false,  // ❌ ŠPATNĚ!
```

**Mělo by být:**
```typescript
await this.channel.assertExchange(config.RABBIT_EXCHANGE_NAME, "topic", {
    durable: true,   // ✅ SPRÁVNĚ!
```

---

## 📚 DOKUMENTACE

- Detailní vysvětlení → `POROVNANI.md`
- Node.js verze → `setup-retry-infrastructure.js`
- Shell verze → `gitbash/2-setup-retry.sh`
- RabbitMQ Plan → `/c/Workspace/infrastructure/rabbitmq-retry-plan.md`
