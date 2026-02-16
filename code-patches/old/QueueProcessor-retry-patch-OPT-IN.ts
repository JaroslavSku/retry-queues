// PATCH pro C:\Workspace\core\src\integration-engine\queueprocessors\QueueProcessor.ts
//
// ⚠️ DŮLEŽITÉ: Tento patch přidává retry logiku pouze pro fronty s x-dead-letter-exchange!
// Fronty BEZ retry (bez DLX) budou fungovat jako dosud (nack = zpráva zmizí).
//
// INSTRUKCE:
// 1. Přidej tyto metody pod constructor (za řádek 23)
// 2. Nahraď catch blok v defaultProcessor (řádky 104-120)

// ========== PŘIDAT PO ŘÁDKU 23 (pod constructor) ==========

    /**
     * Whitelist front s retry mechanismem
     * Pouze tyto fronty budou mít retry logic s MAX_RETRIES check
     */
    private static readonly RETRY_ENABLED_QUEUES = [
        'dataplatform.wastecollection.iTopDownloadTaskRetry',
        // Přidej další fronty, které MAJÍ mít retry:
        // 'dataplatform.energetics.fetchVpalacXHoursData',
        // 'dataplatform.parkings.saveIptOictParkingData',
    ];

    /**
     * Check if queue has retry enabled
     */
    private isRetryEnabled(queueName: string): boolean {
        return QueueProcessor.RETRY_ENABLED_QUEUES.some(q => queueName.includes(q));
    }

    /**
     * Get retry count from x-death header (only works if queue has x-dead-letter-exchange!)
     */
    private getRetryCount(msg: ConsumeMessage): number {
        const death = (msg.properties.headers?.['x-death'] as any) || [];
        if (!Array.isArray(death)) return 0;
        return death.reduce((sum: number, d: any) => sum + (d?.count || 0), 0);
    }

    /**
     * Publish message to DLQ after max retries
     */
    private publishToDlq(routingKey: string, content: Buffer, headers: any = {}): void {
        this.channel.publish('dataplatform.dlq', routingKey, content, {
            persistent: true,
            headers: { ...headers, reason: 'max_retries' },
            contentType: 'application/json',
        });
        log.warn(`[DLQ] Message sent to poison queue: ${routingKey}`);
    }

// ========== NAHRADIT CATCH BLOK (řádky 104-120) ==========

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
                    // Max retries reached -> send to DLQ and ack
                    this.channel.ack(msg);
                    this.publishToDlq(
                        msg.fields.routingKey,
                        msg.content,
                        { ...msg.properties.headers, 'x-retry-count': retries }
                    );
                    log.error(`[<] ${this.definition.queuePrefix}.${name}: max retries (${retries}) reached -> DLQ`);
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

// ========== ALTERNATIVA: Automatická detekce z queue arguments ==========
//
// Pokud nechceš whitelist, můžeš detekovat x-dead-letter-exchange automaticky:
//
// protected async registerQueue = (name: string, ...) => {
//     const queueOptions: any = { ... };
//
//     // Automaticky přidej retry pro specifické fronty
//     const RETRY_QUEUES = ['iTopDownloadTaskRetry', 'fetchVpalacXHoursData'];
//     if (RETRY_QUEUES.some(q => name.includes(q))) {
//         queueOptions.arguments['x-dead-letter-exchange'] = 'dataplatform.retry';
//         this.retryEnabledQueues.add(name);  // Track internally
//     }
//
//     const q = await this.channel.assertQueue(name, queueOptions);
//     // ...
// }
//
// Pak v catch bloku:
// if (this.retryEnabledQueues.has(name)) { ... }

// ========== POZNÁMKY ==========
//
// 1. WHITELIST přístup (doporučeno pro jasnost):
//    - Explicitní seznam front s retry
//    - Snadný přehled co má/nemá retry
//    - Můžeš přidat/odebrat kdykoli
//
// 2. AUTOMATICKÁ DETEKCE (pokročilé):
//    - Track internally které fronty mají DLX při registerQueue
//    - Složitější implementace
//    - Může být mylné (pokud někdo přidá DLX ručně)
//
// 3. PER-WORKER FLAG (alternativa):
//    - V každém Task.ts přidej: public readonly retryEnabled = true/false
//    - Pak v QueueProcessor check this.retryEnabled
//    - Nejčistší approach, ale vyžaduje změny v každém workeru
