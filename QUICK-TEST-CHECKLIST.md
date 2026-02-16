# 🚀 Quick Test Checklist - RabbitMQ Retry

**Použij tento checklist pro rychlé testování retry mechanismu**

## ✅ Pre-Test Checklist

- [ ] **⚠️ Setup retry infrastructure (FIRST TIME!)**: `bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh`
  - Vytvoří `dataplatform.retry.shared` queue + bindings
  - **BEZ TOHOTO RETRY NEFUNGUJE!**
- [ ] **Build core**: `cd /c/Workspace/core && npm run build`
- [ ] **Verify whitelist**: `grep RETRY_ENABLED_QUEUES /c/Workspace/core/src/integration-engine/queueprocessors/QueueProcessor.ts`
- [ ] **Test queue má worker**: Použít `refreshSensorVendorData` (existuje) nebo `iTopDownloadTaskRetry`

## 🧹 Clean Start (KRITICKÉ!)

```bash
# 1. Stop integration-engine
taskkill //F //IM node.exe

# 2. Delete test queue (nebo všechny pro čistý test)
python /c/Workspace/rabbit-scripts/rabbitmqadmin delete queue name=dataplatform.wastecollection.refreshSensorVendorData

# 3. Clear ts-node cache
rm -rf /c/Workspace/integration-engine/.ts-node
rm -rf /c/Workspace/core/.ts-node
```

## 🏃 Start & Verify

```bash
# 1. Start integration-engine
cd /c/Workspace/integration-engine
npm run dev-start > test.log 2>&1 &

# 2. Wait for startup (40+ seconds)
sleep 45

# 3. Check logs for [RETRY] Enabled
grep "[RETRY] Enabled" test.log

# Expected output:
# [RETRY] Enabled for queue: dataplatform.wastecollection.refreshSensorVendorData
```

## 🔍 Verify DLX Configuration

```bash
curl -s -u guest:guest http://localhost:15672/api/queues/%2F/dataplatform.wastecollection.refreshSensorVendorData | python -c "import sys, json; d=json.load(sys.stdin); print('DLX:', d.get('arguments', {}).get('x-dead-letter-exchange'))"
```

**✅ Expected**: `DLX: dataplatform.retry`
**❌ Wrong**: `DLX: dataplatform` nebo `DLX: None`

## 🧪 Send Test Message (Optional)

```bash
python /c/Workspace/rabbit-scripts/rabbitmqadmin publish \
  exchange=dataplatform \
  routing_key="cron.dataplatform.wastecollection.refreshSensorVendorData" \
  payload='{"test":"retry-demo","timestamp":"'$(date +%s)'"}' \
  properties='{"delivery_mode":2,"content_type":"application/json"}'
```

**Watch logs** pro retry behavior:
- První fail: `nack (retry 1/3)`
- Druhý fail: `nack (retry 2/3)`
- Třetí fail: `nack (retry 3/3)`
- Final: `max retries (3) reached → DLQ`

## ⚠️ Troubleshooting

### Problem: Zprávy jdou do retry ale NEVRACEJÍ SE (KRITICKÉ!)
- **Cause**: Chybí druhý binding pro retry return! RabbitMQ používá queue name jako routing key
- **Check**: `python /c/Workspace/rabbit-scripts/rabbitmqadmin list bindings | grep iTopDownloadTaskRetry`
- **Expected**: DVA bindings (*.queue.name a queue.name)
- **Fix**: QueueProcessor automaticky přidává druhý binding (řádek ~227). Pokud chybí, rebuild core + restart IE.

### Problem: Zprávy se nevracejí do queue (NEJČASTĚJŠÍ!)
- **Cause**: Setup script NEBYL SPUŠTĚN - `dataplatform.retry.shared` neexistuje
- **Check**: `python /c/Workspace/rabbit-scripts/rabbitmqadmin list queues | grep retry.shared`
- **Fix**: Spustit `bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh`

### Problem: "nack (no retry, message lost)"
- **Cause**: Queue name mismatch v `isRetryEnabled()`
- **Check**: Je v catch bloku `\`${this.definition.queuePrefix}.${name}\``?
- **Fix**: Přidej prefix v [QueueProcessor.ts:154](C:\Workspace\core\src\integration-engine\queueprocessors\QueueProcessor.ts#L154)

### Problem: Queue má wrong DLX
- **Cause**: `...queueOptions` spread přepisuje queueArgs
- **Check**: Je v assertQueue `...queueOptions`?
- **Fix**: Odstraň spread v [QueueProcessor.ts:216-221](C:\Workspace\core\src\integration-engine\queueprocessors\QueueProcessor.ts#L216-L221)

### Problem: 406 PRECONDITION-FAILED
- **Cause**: Queue už existuje se starou konfigurací
- **Fix**: Smaž queue před testem (krok 2 v Clean Start)

### Problem: Queue se nevytvoří
- **Cause**: Worker pro tuto frontu neexistuje
- **Fix**: Použij `refreshSensorVendorData` která MA worker

## 🎯 Success Criteria

✅ Log ukazuje: `[RETRY] Enabled for queue: dataplatform.wastecollection.refreshSensorVendorData`
✅ Curl ukazuje: `DLX: dataplatform.retry`
✅ Queue existuje v RabbitMQ UI
✅ Test message triggeruje retry behavior (pokud posláno)

---

**Reference**: [KEY-FINDINGS-FINAL.md](C:\Workspace\rabbit-scripts\KEY-FINDINGS-FINAL.md)
**Visual Guide**: [RABBIT-RETRY-GUIDE.html](C:\Workspace\rabbit-scripts\RABBIT-RETRY-GUIDE.html)
