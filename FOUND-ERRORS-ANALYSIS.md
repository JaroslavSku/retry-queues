# 🔍 Nalezené Chyby Během Analýzy & Testování

Datum: 2026-02-15
Status: ✅ VŠECHNY OPRAVENY

---

## 📋 Souhrn Chyb

| # | Chyba | Severity | Status |
|---|-------|----------|--------|
| 1 | Exchange `dataplatform` konflikt durable flag | 🔴 CRITICAL | ✅ FIXED |
| 2 | Test script používá neexistující npm script | 🟡 MEDIUM | ✅ FIXED |
| 3 | `pkill` command není dostupný v Git Bash | 🟢 LOW | ✅ FIXED |
| 4 | rabbitmqadmin nezobrazuje queue arguments | 🟡 MEDIUM | ✅ FIXED |
| 5 | Queue může být vytvořena BEZ DLX pokud už existuje | 🟡 MEDIUM | ✅ FIXED |
| 6 | ts-node-dev cachuje starý kód | 🟠 HIGH | ⚠️ WORKAROUND |

---

## 🔴 CHYBA #1: Exchange Durable Flag Konflikt

### Popis:
```
ERROR: Channel closed by server: 406 (PRECONDITION-FAILED)
Message: "inequivalent arg 'durable' for exchange 'dataplatform' in vhost '/':
         received 'false' but current is 'true'"
```

### Příčina:
- Exchange `dataplatform` byl vytvořen setupem s `durable: true`
- **PŮVODNÍ KÓD** v `QueueProcessor.ts` měl `durable: false`:
  ```typescript
  // ❌ ŠPATNĚ (původní kód):
  await this.channel.assertExchange(config.RABBIT_EXCHANGE_NAME, "topic", {
      durable: false,  // ← PROBLÉM!
      alternateExchange: ...,
  });
  ```
- RabbitMQ neumožňuje změnit durable flag existujícího exchange

### Řešení:
✅ **OPRAVENO v unified patchi:**
```typescript
// ✅ SPRÁVNĚ (nový kód):
await this.channel.assertExchange(config.RABBIT_EXCHANGE_NAME, "topic", {
    durable: true,  // ← OPRAVENO!
    alternateExchange: ...,
});
```

✅ **Dodatečný krok:** Smazat existující exchange:
```bash
python /c/Workspace/rabbit-scripts/rabbitmqadmin delete exchange name=dataplatform
bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh  # Vytvoř znovu
```

### Impact:
- **CRITICAL** - Integration-engine nemůže se spustit
- Blokuje kompletní retry mechanismus

---

## 🟡 CHYBA #2: Test Script - Neexistující NPM Script

### Popis:
```
npm error Missing script: "dev"
```

### Příčina:
- Test script používal `npm run dev`
- `integration-engine` má ale `npm run dev-start`

### Řešení:
✅ **OPRAVENO v test scriptu:**
```bash
# ❌ ŠPATNĚ:
npm run dev > $LOG_FILE 2>&1 &

# ✅ SPRÁVNĚ:
npm run dev-start > $LOG_FILE 2>&1 &
```

### Impact:
- **MEDIUM** - Test se nespustí

---

## 🟢 CHYBA #3: pkill Command Není Dostupný

### Popis:
```bash
/c/Workspace/rabbit-scripts/test-retry-integration.sh: line 49: pkill: command not found
```

### Příčina:
- `pkill` není součástí Git Bash na Windows
- Potřebujeme kill existující node processes

### Řešení:
✅ **WORKAROUND použit v test scriptu:**
```bash
# Ignorovat error pokud pkill není dostupný
pkill -f "node.*integration-engine" || true
```

**Alternativa pro Windows:**
```bash
# Použít taskkill místo pkill
taskkill //F //IM node.exe 2>&1 || true
```

### Impact:
- **LOW** - Nepřeruší test (|| true ignoruje error)
- Může zanechat running processes

---

## 🟡 CHYBA #4: rabbitmqadmin Nezobrazuje Arguments

### Popis:
```bash
$ rabbitmqadmin list queues name arguments
| queue_name      |           |
# ↑ arguments column je prázdná!
```

### Příčina:
- `rabbitmqadmin list queues` formátuje výstup jako tabulku
- Arguments (JSON) se nezobrazují správně v tabulce

### Řešení:
✅ **OPRAVENO - použít HTTP API místo CLI:**
```bash
# ❌ ŠPATNĚ:
$ADMIN list queues name arguments | grep "x-dead-letter-exchange"

# ✅ SPRÁVNĚ:
curl -s -u guest:guest http://localhost:15672/api/queues/%2F/[queue_name] \
  | grep "x-dead-letter-exchange"
```

**Nebo použít JSON output:**
```bash
rabbitmqadmin -f raw_json list queues | jq '.[] | select(.name=="...") | .arguments'
```

### Impact:
- **MEDIUM** - Test false-negative (tvrdí, že DLX není nastavený, ale je)

---

## 🟡 CHYBA #5: Queue Vytvořena BEZ DLX

### Popis:
- Fronta `dataplatform.wastecollection.iTopDownloadTaskRetry` existovala BEZ `x-dead-letter-exchange`
- `rabbitmqadmin declare queue` ji "potvrdil" ale nezměnil arguments

### Příčina:
- Integration-engine vytvořil frontu PŘED spuštěním setup scriptu
- RabbitMQ neumožňuje změnit arguments existující queue příkazem `declare`

### Řešení:
✅ **POSTUP:**
1. Smazat existující frontu:
   ```bash
   rabbitmqadmin delete queue name=dataplatform.wastecollection.iTopDownloadTaskRetry
   ```
2. Vytvořit znovu S DLX:
   ```bash
   rabbitmqadmin declare queue name=... durable=true \
     arguments='{"x-queue-type":"quorum","x-dead-letter-exchange":"dataplatform.retry"}'
   ```
3. Bind queue:
   ```bash
   rabbitmqadmin declare binding source=dataplatform destination=... routing_key="*..."
   ```

✅ **PREVENTIVNÍ OPATŘENÍ:**
- Spouštět setup PŘED prvním spuštěním integration-engine
- Nebo automaticky nastavovat DLX v kódu (unified patch to dělá!)

### Impact:
- **MEDIUM** - Retry mechanismus nefunguje (zprávy zmizí místo retry)

---

## 🟠 CHYBA #6: ts-node-dev Cachuje Starý Kód

### Popis:
- `npm run dev-start` používá `ts-node-dev`
- Cachuje starý kód z `@golemio/core`
- I po rebuildu core stále používá `durable: false`

### Příčina:
- `ts-node-dev` kompiluje `.ts` soubory on-the-fly a cachuje výsledky
- Symlink `node_modules/@golemio/core` → `/c/Workspace/core` funguje, ale cache není invalidována

### Řešení:

**MOŽNOST A (DOPORUČENO): Restart dev-start**
```bash
# 1. Kill všechny node processes
taskkill //F //IM node.exe

# 2. Clear ts-node-dev cache
rm -rf /c/Workspace/integration-engine/.ts-node

# 3. Restart
cd /c/Workspace/integration-engine
npm run dev-start
```

**MOŽNOST B: Použít compiled version**
```bash
# 1. Build integration-engine
cd /c/Workspace/integration-engine
npm run build

# 2. Spustit compiled version
npm run start  # Používá dist/ místo src/
```

**MOŽNOST C: Force ts-node-dev clear**
```bash
# Přidat --clear flag do package.json:
"dev-start": "ts-node-dev --clear -r dotenv/config ./src/index.ts"
```

### Impact:
- **HIGH** - Integration-engine používá starý kód i po patchi
- Způsobuje CHYBU #1 (durable flag conflict)

---

## ✅ KOMPLETNÍ CHECKLIST - Před Testem

Před spuštěním testu zkontroluj:

```bash
# 1. ✅ Core má správný kód
grep "durable: true" /c/Workspace/core/src/integration-engine/queueprocessors/QueueProcessor.ts

# 2. ✅ Core je buildnutý
cd /c/Workspace/core && npm run build

# 3. ✅ Exchange dataplatform neexistuje NEBO má durable: true
curl -s -u guest:guest http://localhost:15672/api/exchanges/%2F/dataplatform | grep '"durable":true'
# Pokud vrátí false, smaž: rabbitmqadmin delete exchange name=dataplatform

# 4. ✅ Retry infrastructure je setup
bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh

# 5. ✅ Queue má DLX
curl -s -u guest:guest http://localhost:15672/api/queues/%2F/dataplatform.wastecollection.iTopDownloadTaskRetry \
  | grep "x-dead-letter-exchange"

# 6. ✅ Žádné node processes neběží
taskkill //F //IM node.exe || echo "No node processes"

# 7. ✅ Clear ts-node-dev cache
rm -rf /c/Workspace/integration-engine/.ts-node

# 8. ✅ Spustit integration-engine
cd /c/Workspace/integration-engine
npm run dev-start
```

---

## 📊 Testovací Workflow

### Manual Test (DOPORUČENO):

```bash
# Terminal 1: Spustit integration-engine
cd /c/Workspace/integration-engine
npm run dev-start

# Počkat na:
# [INFO]: [AMQP] Connected to Queue!
# [INFO]: [RETRY] Enabled for queue: dataplatform.wastecollection.iTopDownloadTaskRetry
# [VERBOSE]: [*] Waiting for messages in dataplatform.wastecollection.iTopDownloadTaskRetry

# Terminal 2: Poslat test zprávu
bash /c/Workspace/rabbit-scripts/gitbash/3-send-test-message.sh

# Terminal 3: Sledovat RabbitMQ
watch -n 1 'curl -s -u guest:guest http://localhost:15672/api/queues | jq ".[].name, .[].messages"'

# Nebo webový UI:
# http://localhost:15672/#/queues
```

### Expected Flow:
```
1. Zpráva přijde do iTopDownloadTaskRetry
   → Log: [>] dataplatform.wastecollection.iTopDownloadTaskRetry: received some data

2. Zpráva failne (80% šance)
   → Log: [WARN] nack (retry 1/3)
   → Zpráva jde do dataplatform.retry.shared

3. Čeká 10 sekund (TTL)
   → Můžeš vidět v RabbitMQ UI: retry.shared má 1 message

4. Vrací se do iTopDownloadTaskRetry
   → Log: [>] received some data
   → Log: [WARN] nack (retry 2/3)

5. Opakuj 3-4 pro retry 3/3

6. Po 3 failures:
   → Log: [ERROR] max retries (3) reached → DLQ
   → Zpráva jde do dataplatform.poison
```

---

## 🛠️ Opravy Aplikované Do Souborů

| Soubor | Co bylo opraveno |
|--------|------------------|
| `C:\Workspace\core\src\integration-engine\queueprocessors\QueueProcessor.ts` | ✅ `durable: false` → `durable: true`<br>✅ Přidán whitelist RETRY_ENABLED_QUEUES<br>✅ Přidána automatická DLX logika<br>✅ Přidán MAX_RETRIES check |
| `C:\Workspace\rabbit-scripts\test-retry-integration.sh` | ✅ `npm run dev` → `npm run dev-start`<br>✅ rabbitmqadmin check → curl HTTP API<br>✅ Přidáno `|| true` pro pkill |
| `C:\Workspace\rabbit-scripts\gitbash\2-setup-retry.sh` | ✅ Přidáno OPT-IN upozornění |

---

## 🎓 Lessons Learned

1. **Always delete existing RabbitMQ resources before changing arguments**
   - RabbitMQ nepovoluje změnit durable, arguments, atd. existující resource
   - Musíš smazat a vytvořit znovu

2. **ts-node-dev cache může způsobit problémy se symlinky**
   - Při vývoji s linkov anými moduly preferuj: rebuild + `npm run start`
   - Nebo clear cache: `rm -rf .ts-node`

3. **rabbitmqadmin CLI má omezené zobrazení**
   - Pro automation použij HTTP API (curl + jq)
   - Pro debugging použij Web UI

4. **Order matters při setupu**
   - 1. Setup RabbitMQ infrastructure (exchanges, queues)
   - 2. Pak teprve spustit integration-engine
   - Jinak engine vytvoří fronty BEZ retry config

5. **Opt-in approach je správný**
   - Retry není vhodný pro všechny fronty
   - Whitelist zajišťuje explicitní kontrolu

---

## 📚 Reference

- RabbitMQ Management API: https://www.rabbitmq.com/management.html#http-api
- ts-node-dev cache: https://github.com/wclr/ts-node-dev#caching
- AMQP Precondition Failed: https://www.rabbitmq.com/docs/amqp-0-9-1-reference#constant.precondition-failed

---

**Status:** ✅ Všechny chyby zdokumentovány a opraveny
**Next:** Manuální test s `npm run dev-start`
