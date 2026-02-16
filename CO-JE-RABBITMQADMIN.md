# 🐰 Co Je `rabbitmqadmin`?

## 🎯 Jednoduše

```
rabbitmqadmin = Python CLI tool na správu RabbitMQ z terminálu
             = Komunikuje s RabbitMQ Management API
             = Alternativa k RabbitMQ Management UI (webová stránka)
```

---

## 📍 Odkud Se Stahuje?

```
http://localhost:15672/cli/rabbitmqadmin
```

**Co je tam:**
- Python skript (~30KB)
- Je součástí RabbitMQ Management pluginu
- Nemusí se instalovat, jen se stáhne

**Co máš:**
```
C:\Users\Użytkownik\Downloads\rabbitmqadmin

↓ Přesuň do:

C:\Workspace\rabbit-scripts\rabbitmqadmin
```

---

## 💻 Jak Se Používá

```bash
# Syntaxe:
python /c/Workspace/rabbit-scripts/rabbitmqadmin COMMAND [parametry]

# Příklady:

# 1. Deklarovat exchange
python rabbitmqadmin declare exchange name=myex type=topic durable=true
                      ↑            ↑    ↑       ↑      ↑
                      příkaz       typ  parametr parametr

# 2. Deklarovat queue
python rabbitmqadmin declare queue name=myqueue durable=true \
  arguments='{"x-message-ttl":10000}'

# 3. Bindovat queue
python rabbitmqadmin declare binding \
  source=myex destination=myqueue routing_key="*.myqueue"

# 4. Listovat queues
python rabbitmqadmin list queues

# 5. Smazat queue
python rabbitmqadmin delete queue name=myqueue

# 6. Publikovat zprávu
python rabbitmqadmin publish \
  exchange=myex routing_key="test" payload='{"msg":"hello"}'

# 7. Vzít zprávu z queue
python rabbitmqadmin get queue=myqueue
```

---

## 🔧 Jak Funguje Uvnitř

```
rabbitmqadmin (Python script)
    ↓
Parse command-line args
    ↓
Build HTTP request
    ↓
Call RabbitMQ Management API
    ↓
http://localhost:15672/api/exchanges/...
http://localhost:15672/api/queues/...
http://localhost:15672/api/bindings/...
    ↓
HTTP response (JSON)
    ↓
Format and print output
```

**Příklad:**
```bash
$ python rabbitmqadmin declare queue name=test durable=true

# Interně:
# 1. Parsování: declare queue name=test durable=true
# 2. HTTP: PUT http://localhost:15672/api/queues/%2F/test
#    Headers: Authorization: Basic Z3Vlc3Q6Z3Vlc3Q=
#    Body: {"durable": true}
# 3. Odpověď: 201 Created
# 4. Output: +--------+
#            | name   |
#            +--------+
#            | test   |
#            +--------+
```

---

## 🔐 Autentifikace

```bash
# Defaultně používá guest/guest

# S vlastnými credentials:
python rabbitmqadmin --username=admin --password=secret123 list queues

# Nebo přes environment:
export RABBITMQ_USER=admin
export RABBITMQ_PASSWORD=secret123
python rabbitmqadmin list queues
```

---

## 📊 Co To Je Ve Skutečnosti

```
rabbitmqadmin je jen HTTP klient, který překládá CLI příkazy
na HTTP API volání k RabbitMQ Management UI.

Stejné věci co dělá rabbitmqadmin lze dělat přes:
```

| Přístup | Jak |
|---------|-----|
| **Webová UI** | http://localhost:15672 → klik na tlačítka |
| **CLI (rabbitmqadmin)** | `rabbitmqadmin declare queue name=test` |
| **curl/HTTP API** | `curl -u guest:guest http://localhost:15672/api/queues/%2F/test -X PUT -d '{"durable":true}'` |
| **Node.js (amqplib)** | `channel.assertQueue('test', {durable: true})` |
| **RabbitMQ CLI** | `rabbitmqctl` (má omezenější funkce) |

---

## 🎯 SROVNĚNÍ: Kdy Jaký Tool Použít

### `rabbitmqadmin` (CLI tool)
**Použití:**
- ✅ Jednorazový setup (testování, lokální vývoj)
- ✅ Debugging z terminálu
- ✅ Skripty pro setup nové environment
- ✅ Když chceš vidět co se děje step-by-step

**Příklady:**
```bash
# Setup
bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh

# Debug
python rabbitmqadmin list queues
python rabbitmqadmin get queue=myqueue
```

---

### `amqplib` (Node.js knihovna)
**Použití:**
- ✅ V kódu aplikace
- ✅ Automatické asserty při startu
- ✅ Přímo v Worker procesu
- ✅ Bez CLI závislostí

**Příklady:**
```javascript
// V Node.js aplikaci
await channel.assertQueue('test', {durable: true});
await channel.bindQueue('test', 'myex', '*');
```

---

### `rabbitmq-management-ui` (Webová stránka)
**Použití:**
- ✅ Sledování (monitoring)
- ✅ Debugging (visuální queues, messages)
- ✅ Jednoduché operace (klik na tlačítka)
- ✅ Pro non-technical users

**Přístup:**
```
http://localhost:15672
Login: guest/guest
```

---

## 📋 PŘÍKAZY KTERÁ JSME POUŽÍVALI

```bash
# Setup infrastruktury (z skriptu):
rabbitmqadmin declare exchange ...
rabbitmqadmin declare queue ...
rabbitmqadmin declare binding ...

# Test (poslat zprávu):
rabbitmqadmin publish \
  exchange=dataplatform \
  routing_key="..." \
  payload='{"test":"data"}'

# Debug (vidět co je ve frontě):
rabbitmqadmin get queue=dataplatform.wastecollection.iTopDownloadTaskRetry
rabbitmqadmin list queues

# Cleanup:
rabbitmqadmin delete queue name=...
rabbitmqadmin delete exchange name=...
```

---

## 🚀 Kdy To Potřebuješ

```
1. PŘI PRVNÍM SPUŠTĚNÍ:
   bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh
   ← Používá rabbitmqadmin na setup
   ← Stačí JEDNOU na začátku

2. BĚHEM VÝVOJE:
   python rabbitmqadmin list queues
   python rabbitmqadmin get queue=...
   ← Na debugging

3. BĚHEM TESTU:
   bash /c/Workspace/rabbit-scripts/gitbash/3-send-test-message.sh
   ← Používá rabbitmqadmin na poslání zprávy

4. NA KONCI:
   bash /c/Workspace/rabbit-scripts/gitbash/4-cleanup.sh
   ← Používá rabbitmqadmin na smazání front
```

---

## ⚠️ POZOR

```bash
# ŠPATNĚ (rabbitmqadmin není v PATH):
rabbitmqadmin declare queue ...

# SPRÁVNĚ (buď full path, nebo přidej do PATH):
python /c/Workspace/rabbit-scripts/rabbitmqadmin declare queue ...

# Nebo přidej do PATH:
export PATH="/c/Workspace/rabbit-scripts:$PATH"
rabbitmqadmin declare queue ...
```

---

## 📚 REFERENCE

- **RabbitMQ Management**: http://localhost:15672
- **RabbitMQ API docs**: https://www.rabbitmq.com/management-plugin.html
- **CLI man page**: `rabbitmqadmin --help`
