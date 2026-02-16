// ═══════════════════════════════════════════════════════════════════════════
// KOMPLETNÍ PATCH pro QueueProcessor.ts - OPT-IN RETRY MECHANISMUS
// ═══════════════════════════════════════════════════════════════════════════
//
// CESTA: C:\Workspace\core\src\integration-engine\queueprocessors\QueueProcessor.ts
//
// ⚠️ DŮLEŽITÉ: Tento patch přidává retry mechanismus POUZE pro vybrané fronty!
// Ostatní fronty zůstanou BEZ retry (standardní chování).
//
// CO TENTO PATCH DĚLÁ:
// 1. Přidává whitelist RETRY_ENABLED_QUEUES
// 2. Automaticky nastavuje x-dead-letter-exchange při registerQueue()
// 3. Přidává MAX_RETRIES logiku do catch bloku
// 4. Opravuje bug: durable: false → true pro exchange
//
// ═══════════════════════════════════════════════════════════════════════════

// ┌─────────────────────────────────────────────────────────────────────────┐
// │ KROK 1: Přidej whitelist a helper metody ZA ŘÁDEK 23 (za constructor)  │
// └─────────────────────────────────────────────────────────────────────────┘

    /**
     * ⚠️ OPT-IN WHITELIST: Fronty s retry mechanismem
     * Pouze fronty v tomto seznamu budou mít retry (DLX + MAX_RETRIES).
     *
     * Přidej/odeber fronty podle potřeby:
     */
    private static readonly RETRY_ENABLED_QUEUES = [
        'dataplatform.wastecollection.iTopDownloadTaskRetry',

        // Přidej další fronty, které MAJÍ mít retry:
        // 'dataplatform.energetics.fetchVpalacXHoursData',
        // 'dataplatform.parkings.saveIptOictParkingData',
    ];

    /**
     * Kontrola zda fronta má retry enabled (na základě whitelistu)
     */
    private isRetryEnabled(queueName: string): boolean {
        return QueueProcessor.RETRY_ENABLED_QUEUES.some(q => queueName.includes(q));
    }

    /**
     * Získej retry count z x-death header
     * (funguje JEN pokud fronta má x-dead-letter-exchange!)
     */
    private getRetryCount(msg: ConsumeMessage): number {
        const death = (msg.properties.headers?.['x-death'] as any) || [];
        if (!Array.isArray(death)) return 0;
        return death.reduce((sum: number, d: any) => sum + (d?.count || 0), 0);
    }

    /**
     * Publikuj zprávu do DLQ po dosažení MAX_RETRIES
     */
    private publishToDlq(routingKey: string, content: Buffer, headers: any = {}): void {
        this.channel.publish('dataplatform.dlq', routingKey, content, {
            persistent: true,
            headers: { ...headers, reason: 'max_retries' },
            contentType: 'application/json',
        });
        log.warn(`[DLQ] Message sent to poison queue: ${routingKey}`);
    }

// ┌─────────────────────────────────────────────────────────────────────────┐
// │ KROK 2: NAHRAĎ registerQueue() metodu (řádky 126-150)                  │
// └─────────────────────────────────────────────────────────────────────────┘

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

// ┌─────────────────────────────────────────────────────────────────────────┐
// │ KROK 3: NAHRAĎ catch blok v defaultProcessor (řádky 104-120)           │
// └─────────────────────────────────────────────────────────────────────────┘

        } catch (err) {
            // Handling critical errors or datasets warnings
            const errObject: IExtendedGolemioErrorObject = IntegrationErrorHandler.handle(
                this.fillQueueAndModuleNames(err, name)
            );

            // If error is not critical the warning is logged and message is acknowledged
            if (errObject.ack) {
                this.channel.ack(msg);
                log.verbose(`[<] ${this.definition.queuePrefix}.${name}: acked (non-critical error)`);
            } else if (this.isRetryEnabled(name)) {
                // ✅ Retry je ENABLED pro tuto frontu (má x-dead-letter-exchange)
                const retries = this.getRetryCount(msg);
                const MAX_RETRIES = Number(process.env.AMQP_MAX_RETRIES ?? 3);

                if (retries >= MAX_RETRIES) {
                    // Max retries reached → send to DLQ and ack
                    this.channel.ack(msg);
                    this.publishToDlq(
                        msg.fields.routingKey,
                        msg.content,
                        { ...msg.properties.headers, 'x-retry-count': retries }
                    );
                    log.error(`[<] ${this.definition.queuePrefix}.${name}: max retries (${retries}) reached → DLQ`);
                } else {
                    // Retry via DLX (zpráva jde do dataplatform.retry.shared, čeká 10s, vrací se zpět)
                    this.channel.nack(msg, false, false);
                    log.warn(`[<] ${this.definition.queuePrefix}.${name}: nack (retry ${retries + 1}/${MAX_RETRIES})`);
                }
            } else {
                // ❌ Retry je DISABLED pro tuto frontu (nemá x-dead-letter-exchange)
                // Nack = zpráva zmizí (protože není kam ji poslat)
                this.channel.nack(msg, false, false);
                log.error(`[<] ${this.definition.queuePrefix}.${name}: nack (no retry, message lost)`);
            }

            if (errObject.exit) {
                process.exit(1);
            }
        }

// ═══════════════════════════════════════════════════════════════════════════
// CHECKLIST PO APLIKACI PATCHE:
// ═══════════════════════════════════════════════════════════════════════════
//
// ✅ 1. Přidán whitelist RETRY_ENABLED_QUEUES (za constructor)
// ✅ 2. Přidány 3 helper metody (isRetryEnabled, getRetryCount, publishToDlq)
// ✅ 3. Upravena registerQueue() metoda (řádky 126-150)
// ✅ 4. Upraven catch blok v defaultProcessor (řádky 104-120)
// ✅ 5. Opraveno durable: false → true pro exchange
//
// ═══════════════════════════════════════════════════════════════════════════
// TESTOVÁNÍ:
// ═══════════════════════════════════════════════════════════════════════════
//
// 1. Build core:
//    cd C:\Workspace\core
//    npm run build
//
// 2. Restart integration-engine:
//    npm run dev
//
// 3. Zkontroluj logy → měl bys vidět:
//    [RETRY] Enabled for queue: dataplatform.wastecollection.iTopDownloadTaskRetry
//    [RETRY] Disabled for queue: ... (ostatní fronty)
//
// 4. Zkontroluj RabbitMQ UI (http://localhost:15672/#/queues):
//    - iTopDownloadTaskRetry by měla mít: x-dead-letter-exchange = dataplatform.retry
//    - Ostatní queues NEMAJÍ x-dead-letter-exchange
//
// 5. Test retry mechanismu:
//    - Aplikuj ITopDownloadTaskRetry-demo-error.ts patch (simulace chyby)
//    - Pošli test zprávu: bash /c/Workspace/rabbit-scripts/gitbash/3-send-test-message.sh
//    - Sleduj:
//      a) Zpráva failne → nack → jde do dataplatform.retry.shared
//      b) Čeká 10s (TTL)
//      c) Vrací se do iTopDownloadTaskRetry (retry 1/3)
//      d) Po 3 failures → dataplatform.poison (DLQ)
//
// ═══════════════════════════════════════════════════════════════════════════
// PŘIDÁNÍ DALŠÍ FRONTY S RETRY:
// ═══════════════════════════════════════════════════════════════════════════
//
// Chceš přidat retry pro další frontu? Jednoduchý 2-step process:
//
// STEP 1: Přidej do whitelistu (začátek třídy):
//    private static readonly RETRY_ENABLED_QUEUES = [
//        'dataplatform.wastecollection.iTopDownloadTaskRetry',
//        'dataplatform.energetics.fetchVpalacXHoursData',  // ← PŘIDEJ
//    ];
//
// STEP 2: Rebuild + restart
//    cd C:\Workspace\core && npm run build
//    npm run dev (integration-engine)
//
// To je vše! DLX se nastaví automaticky při startu workeru.
//
// ═══════════════════════════════════════════════════════════════════════════
// KONFIGURACE:
// ═══════════════════════════════════════════════════════════════════════════
//
// MAX_RETRIES (default 3):
//    export AMQP_MAX_RETRIES=5
//    nebo změň v kódu: const MAX_RETRIES = 5;
//
// TTL (default 10s):
//    Smaž a vytvoř retry queue s novým TTL:
//    rabbitmqadmin delete queue name=dataplatform.retry.shared
//    rabbitmqadmin declare queue name=dataplatform.retry.shared durable=true \
//      arguments='{"x-message-ttl":5000,"x-dead-letter-exchange":"dataplatform"}'
//
// ═══════════════════════════════════════════════════════════════════════════
// TROUBLESHOOTING:
// ═══════════════════════════════════════════════════════════════════════════
//
// ❓ Retry nefunguje?
//    1. Zkontroluj že fronta má DLX: rabbitmqadmin list queues name arguments
//    2. Zkontroluj že fronta je v RETRY_ENABLED_QUEUES
//    3. Zkontroluj logy: [RETRY] Enabled/Disabled
//    4. Zkontroluj že retry infrastructure je setup:
//       bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh
//
// ❓ Zpráva zmizí místo retry?
//    Fronta NENÍ v whitelistu → přidej ji do RETRY_ENABLED_QUEUES
//
// ❓ Exchange není durable?
//    Smaž exchange a vytvoř znovu (nebo restart RabbitMQ s novým assertem)
//
// ═══════════════════════════════════════════════════════════════════════════
