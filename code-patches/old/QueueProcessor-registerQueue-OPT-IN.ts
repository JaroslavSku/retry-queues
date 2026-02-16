// PATCH pro C:\Workspace\core\src\integration-engine\queueprocessors\QueueProcessor.ts
//
// ⚠️ TENTO PATCH UPRAVUJE registerQueue() ABY AUTOMATICKY PŘIDÁVAL DLX PRO VYBRANÉ FRONTY
//
// INSTRUKCE:
// 1. Přidej whitelist na začátek třídy (za řádek 10)
// 2. Nahraď registerQueue metodu (řádky 126-150)
//
// Výhody tohoto přístupu:
// - Automatické DLX nastavení pro vybrané fronty
// - Není potřeba měnit každý worker
// - Centralizovaný whitelist v QueueProcessor

// ========== PŘIDAT ZA ŘÁDEK 10 (začátek třídy) ==========

    /**
     * Whitelist front s retry mechanismem
     * Pouze tyto fronty budou mít x-dead-letter-exchange automaticky nastavený
     */
    private static readonly RETRY_ENABLED_QUEUES = [
        'dataplatform.wastecollection.iTopDownloadTaskRetry',
        // Přidej další fronty, které MAJÍ mít retry:
        // 'dataplatform.energetics.fetchVpalacXHoursData',
        // 'dataplatform.parkings.saveIptOictParkingData',
    ];

    /**
     * Check if queue has retry enabled based on whitelist
     */
    private isRetryEnabled(queueName: string): boolean {
        return QueueProcessor.RETRY_ENABLED_QUEUES.some(q => queueName.includes(q));
    }

// ========== NAHRADIT registerQueue METODU (řádky 126-150) ==========

    protected registerQueue = async (name: string, key: string, processor: any, queueOptions: any = {}) => {
        if (!config.RABBIT_EXCHANGE_NAME) {
            throw new GeneralError("[AMQP] The ENV variable RABBIT_EXCHANGE_NAME cannot be undefined.", this.constructor.name);
        }

        // Create exchange if not exists
        await this.channel.assertExchange(config.RABBIT_EXCHANGE_NAME, "topic", {
            durable: true,  // ✅ OPRAVA: změněno z false na true!
            alternateExchange: AlternateExchangeCreator.getAltExchangeName(config.RABBIT_EXCHANGE_NAME!),
        });

        // Připrav queue arguments
        const queueArgs: any = {
            "x-queue-type": "quorum",
            ...(queueOptions.arguments || {}),  // Merge existing arguments
        };

        // ✅ OPT-IN: Automaticky přidej DLX pro vybrané fronty
        if (this.isRetryEnabled(name)) {
            queueArgs['x-dead-letter-exchange'] = 'dataplatform.retry';
            log.info(`[RETRY] Enabled for queue: ${name}`);
        } else {
            log.verbose(`[RETRY] Disabled for queue: ${name}`);
        }

        // Create queue
        const q = await this.channel.assertQueue(name, {
            arguments: queueArgs,
            durable: true,
            ...queueOptions,  // Merge other options (ale ne arguments - ty už máme)
        });

        // Bind queue to exchange
        await this.channel.bindQueue(q.queue, config.RABBIT_EXCHANGE_NAME, key);
        log.verbose("[*] Waiting for messages in " + name + ". {key " + key + "}");

        // Listen and consume messages in queue
        const { consumerTag } = await this.channel.consume(name, processor, { noAck: false });
        this.consumers.add(consumerTag);
    };

// ========== POZNÁMKY ==========
//
// ✅ CO SE ZMĚNILO:
// 1. durable: false → durable: true (řádek 135)
//    - Exchange musí být durable aby přežil restart!
//
// 2. Přidán whitelist check: if (this.isRetryEnabled(name))
//    - Pouze fronty v RETRY_ENABLED_QUEUES dostanou DLX
//
// 3. queueArgs merge logika
//    - Existující queueOptions.arguments se mergují
//    - DLX se přidá jen pokud je fronta v whitelistu
//
// 4. Log messages pro debugging
//    - Vidíš v logu které fronty mají/nemají retry
//
// ⚠️ DŮLEŽITÉ:
// - Tento patch MUSÍ být aplikován SPOLEČNĚ s QueueProcessor-retry-patch-OPT-IN.ts!
// - Bez catch blok patche (s MAX_RETRIES logikou) retry nebude fungovat správně
//
// 📋 CHECKLIST PO APLIKACI:
// 1. ✅ Přidán whitelist RETRY_ENABLED_QUEUES
// 2. ✅ Přidána metoda isRetryEnabled()
// 3. ✅ Upravena registerQueue s DLX logikou
// 4. ✅ Opraveno durable: false → true
// 5. ✅ Aplikován také QueueProcessor-retry-patch-OPT-IN.ts (catch blok)
//
// 🧪 TESTOVÁNÍ:
// 1. Build core: cd C:\Workspace\core && npm run build
// 2. Restart integration-engine
// 3. Zkontroluj logy:
//    - Měl bys vidět: [RETRY] Enabled for queue: ...iTopDownloadTaskRetry
//    - A: [RETRY] Disabled for queue: ... (pro ostatní fronty)
// 4. V RabbitMQ Management (http://localhost:15672):
//    - Queue iTopDownloadTaskRetry by měla mít: x-dead-letter-exchange = dataplatform.retry
//    - Ostatní queues NEMAJÍ x-dead-letter-exchange
