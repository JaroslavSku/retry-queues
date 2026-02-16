========================================
  STARÉ PATCHE (DEPRECATED)
========================================

⚠️ NEDOPORUČUJE SE používat tyto patche!

Tyto soubory jsou starší verze patchů, které byly sloučeny
do jednoho kompletního patche:

   QueueProcessor-COMPLETE-OPT-IN.ts

PROČ JSOU ZDE:
--------------

Pro historické účely a pokud by někdo potřeboval jenom část
implementace (např. jen catch blok nebo jen registerQueue).

SOUBORY:
--------

1. QueueProcessor-retry-patch.ts
   → Původní patch BEZ opt-in check
   → Funguje pro VŠECHNY fronty s DLX
   → PROBLÉM: Není selektivní

2. QueueProcessor-retry-patch-OPT-IN.ts
   → Jen catch blok s whitelist
   → PROBLÉM: Chybí automatické DLX nastavení

3. QueueProcessor-registerQueue-OPT-IN.ts
   → Jen registerQueue s automatickým DLX
   → PROBLÉM: Chybí MAX_RETRIES logika

CO POUŽÍT:
----------

✅ QueueProcessor-COMPLETE-OPT-IN.ts (v parent složce)
   → Obsahuje VŠE v jednom patchi
   → Kompletní řešení

========================================
