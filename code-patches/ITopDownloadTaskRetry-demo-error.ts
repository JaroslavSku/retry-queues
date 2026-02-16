// PATCH pro C:\Workspace\waste-collection\src\integration-engine\workers\tasks\ITopDownloadTask.ts
//
// ZMĚNY:
// 1. Změň queueName z "iTopDownloadTask" na "iTopDownloadTaskRetry" (řádek 15)
// 2. Přidej simulovanou chybu do execute() metody (řádky 28-47)

// ========== ZMĚNIT ŘÁDEK 15 ==========

    public readonly queueName = "iTopDownloadTaskRetry"; // ZMĚNĚNO z "iTopDownloadTask"

// ========== NAHRADIT execute() METODU (řádky 28-47) ==========

    protected execute = async (): Promise<void> => {
        // 🔴 DEMO: Simulace transient error (pro testování retry logiky)
        // 80% šance že failne -> uvidíš retry mechanismus v akci
        const shouldFail = Math.random() < 0.8;
        if (shouldFail) {
            throw new GeneralError(
                "🔴 DEMO: Simulated transient error (DB connection timeout)",
                this.constructor.name
            );
        }

        // Původní kód (zůstává stejný):
        try {
            const result = await this.datasource.getData();

            const transformedResult: ISensorCycle[] = await this.iTopTransformation.transform(result);
            await this.sensorCycleRepository.bulkUpdate(transformedResult);

            const downloadMetadata: IITopDownloadHistory = {
                record_date: new Date().toISOString(),
                form_ids: transformedResult.map((element) => element.external_form_id),
            };
            await this.downloadHistory.save(downloadMetadata);
        } catch (error) {
            if (error instanceof GeneralError) {
                throw error;
            }

            throw new GeneralError("Error while executing iTopDownloadTaskRetry.", this.constructor.name, error);
        }
    };

// POZNÁMKY:
// - Po testu odstraň simulovanou chybu (řádky 29-35)
// - Nebo změň pravděpodobnost: Math.random() < 0.3 (30% fail rate)
// - Pro produkci: odstraň celý if (shouldFail) blok
