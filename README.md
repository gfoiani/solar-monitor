# Solar Monitor

**Pannelli SolarEdge e batteria FoxESS in un'unica app Android.** Mostra quanta energia produci, quanta ne
consumi davvero e quanto stai risparmiando, senza passare da un'app all'altra.

*Android app that joins SolarEdge production with FoxESS battery and grid data, in English, German, French, Spanish,
Portuguese and Italian. This page is in Italian; build instructions are in [English](docs/DEVELOPMENT.md).*

**[Scarica l'ultima versione](https://github.com/gfoiani/solar-monitor/releases/latest)** · [Installazione](#installazione) ·
[Quando serve](#quando-serve) · [Privacy](#privacy-e-sicurezza) · [Limiti](#limiti)

| Oggi | Storico | Dove va l'energia | Risparmio | Impianto |
|---|---|---|---|---|
| ![Scheda Oggi: pannelli in produzione, batteria al 100%, energia venduta alla rete](docs/images/oggi.png) | ![Scheda Storico: grafico di produzione e consumo del mese](docs/images/storico.png) | ![Quote di energia da sole, batteria e rete](docs/images/energia.png) | ![Scheda Risparmio: euro risparmiati nel mese](docs/images/risparmio.png) | ![Scheda Impianto: stato e dati di pannelli e batteria](docs/images/impianto.png) |

*Le schermate usano i dati di esempio inclusi nell'app.*

## Perché esiste

Molti impianti nascono con i pannelli e un inverter SolarEdge, e ricevono dopo una batteria con inverter FoxESS.
A quel punto ogni sistema vede solo una parte:

- l'app **SolarEdge** conosce la produzione, ma non la batteria;
- l'app **FoxESS** conosce batteria e rete, ma può segnare **produzione 0**, perché quei pannelli non sono suoi. Di
  conseguenza anche il consumo che mostra è sbagliato.

Nessuna delle due può dirti quanto consumi e quanto risparmi. Solar Monitor legge i dati da entrambe e rifà il conto:

> consumo = produzione + energia comprata + batteria scaricata − energia venduta − batteria caricata

## Cosa mostra

- **Oggi:** cosa succede in questo momento. Due icone colorate dicono se i pannelli producono e se la casa usa energia
  propria o della rete. Sotto trovi la potenza di pannelli, casa e rete e la carica della batteria.
- **Storico:** produzione e consumo per giorno, settimana, mese e anno, con le quote di energia che vengono dal sole,
  dalla batteria e dalla rete. Tocca una barra del grafico per leggerne i valori e ritoccala per tornare al grafico
  intero; tocca il nome di una serie per nasconderla o mostrarla. Mese e anno hanno anche il confronto con la
  produzione degli altri anni.
- **Risparmio:** quanto hai risparmiato in un mese o in un anno, diviso tra pannelli e batteria. Ogni prezzo vale dal
  mese in cui parte: se la tariffa cambia, i mesi passati restano calcolati con quella vecchia.
- **Impianto:** se pannelli e batteria sono in linea e se segnalano problemi, di cosa è fatto l'impianto (potenza
  installata, data di installazione, modelli, capacità e cicli della batteria) e quanto produce ogni pannello rispetto
  agli altri. Un pannello che resta molto indietro può essere in ombra, sporco o guasto.

Quando un dato manca, l'app lo dice invece di mostrare zero.

## Lingua, valuta e tema

L'app parla **italiano, inglese, tedesco, francese, spagnolo e portoghese**. Segue la lingua del telefono; se non la
conosce usa l'inglese. Per sceglierne un'altra vai in **Impostazioni → Lingua**, oppure tocca il mappamondo nella prima
schermata. Date e numeri seguono la lingua e il Paese.

Prezzi e risparmio sono in euro. In **Impostazioni → Valuta** puoi scegliere tra 17 valute: cambia solo il simbolo, i
prezzi già inseriti non vengono convertiti.

L'app è chiara o scura come il telefono. Per tenerla sempre in un modo vai in **Impostazioni → Tema**. La schermata di
avvio segue comunque il telefono.

## Quando serve

| La tua situazione | Cosa ottieni |
|---|---|
| **Pannelli SolarEdge e batteria FoxESS aggiunta dopo** | Tutto: è il caso per cui l'app è nata |
| **L'app FoxESS segna produzione 0** | La produzione vera, presa da SolarEdge, e il consumo ricalcolato |
| **Vuoi sapere se la batteria conviene** | La sua parte di risparmio, separata da quella dei pannelli, mese per mese |
| **Vuoi spostare i consumi nelle ore di sole** | In un'occhiata, se conviene accendere la lavatrice adesso |
| **Hai cambiato contratto della luce** | Il risparmio calcolato con il prezzo giusto per ogni periodo |
| **Carichi la batteria dalla rete** | Quell'energia conta come comprata, non come autoprodotta |
| **Temi che un pannello sia sporco o guasto** | Il confronto tra i pannelli, per mese e per anno, con un segnale su quelli che producono almeno il 25% in meno |
| **Vuoi sapere se l'impianto rende come prima** | La produzione di un mese o di un anno accanto a quella degli anni passati |
| **Sospetti un sensore montato male** | Un avviso quando i due sistemi non concordano |
| **Segui l'impianto di un genitore** | Un'app con testi grandi e frasi semplici, da installare sul suo telefono |
| **Vuoi solo dare un'occhiata** | I dati di esempio, senza inserire nessun account |

Puoi collegare anche un solo servizio, ma con meno informazioni:

| Collegato | Vedi | Non vedi |
|---|---|---|
| **Solo SolarEdge** | Produzione, attuale e passata, confronto tra gli anni e tra i pannelli, dati dei pannelli | Consumo, batteria, rete, risparmio |
| **Solo FoxESS** | Batteria e rete in questo momento, dati della batteria | Produzione, consumo, storico, risparmio, pannelli |

### Quando non fa per te

- **Hai solo apparecchi FoxESS, pannelli compresi:** l'app prende la produzione soltanto da SolarEdge.
- **Hai altre marche** di inverter o di batteria.
- **Vuoi comandare l'impianto**, per esempio decidere quando caricare la batteria: l'app legge e basta.
- **Hai un iPhone.**
- **Ti servono numeri ufficiali** per bollette o pratiche: i risultati sono stime.

## Installazione

Serve un telefono con **Android 7.0 o successivo**.

1. Dal telefono apri la [pagina dell'ultima versione](https://github.com/gfoiani/solar-monitor/releases/latest).
2. Scarica il file che finisce con **`64bit.apk`**. Se non si installa, usa quello che finisce con `32bit.apk`, per i
   telefoni più vecchi.
3. Apri il file. L'app non viene dal Play Store, quindi Android chiede di autorizzare il browser a installare app.
4. Apri Solar Monitor e collega gli account, oppure scegli i dati di esempio.

Gli aggiornamenti non sono automatici. Scarica la nuova versione e installala sopra: account e prezzi restano.

<details>
<summary>Controllare che il file sia autentico</summary>

Tutte le versioni pubblicate qui sono firmate con lo stesso certificato. Con gli strumenti di Android:

```sh
apksigner verify --print-certs solar-monitor-*.apk
```

L'impronta SHA-256 deve essere:

```
270216dec6a9f17220bb00eb959f7a743d1a88c7eea5c2037d1a70c81a47c3e1
```

</details>

## Cosa ti serve

Sotto ogni campo l'app spiega dove trovare il dato.

| Dato | Dove trovarlo |
|---|---|
| **Email e password SolarEdge** | Sono quelle dell'app mySolarEdge |
| **Site ID SolarEdge** | Entra in [monitoring.solaredge.com](https://monitoring.solaredge.com): è il numero dopo `/site/` nell'indirizzo |
| **Chiave API FoxESS** | Entra in [developer-eu.foxesscloud.com/apiKeys](https://developer-eu.foxesscloud.com/apiKeys) e premi **Generate API Key** |
| **Quanto paghi l'energia** | In bolletta, nello «Scontrino dell'energia»: il prezzo medio della «Quota consumi» |
| **Quanto ti pagano quella venduta** | I pagamenti di un anno, di solito del GSE, divisi per i kWh venduti in quell'anno |

I prezzi servono solo per il risparmio: puoi inserirli anche dopo.

## Privacy e sicurezza

- **Nessun server di mezzo.** Il telefono parla direttamente con SolarEdge e FoxESS. L'app non contiene pubblicità né
  strumenti di tracciamento, e chiede ad Android solo l'accesso a internet.
- **Le credenziali restano sul telefono**, cifrate, e ognuna viene inviata solo al suo servizio.
- **Sola lettura.** La chiave FoxESS permetterebbe anche di cambiare le impostazioni dell'inverter: l'app non usa mai
  quelle funzioni. Trattala comunque come una password.
- **Una password rifiutata non viene riprovata da sola**, per non rischiare il blocco dell'account.
- Puoi scollegare un servizio o cancellare tutto da **Impostazioni**.

## Limiti

- **L'accesso a SolarEdge non è ufficiale.** L'app entra come fa il sito web: se SolarEdge lo cambia, la produzione può
  smettere di arrivare finché non esce un aggiornamento. Se il tuo account chiede un codice di verifica all'accesso,
  l'app non riesce a entrare.
- **Provata su un solo impianto reale**, in Italia. Su impianti diversi alcuni valori potrebbero essere letti male:
  all'inizio confrontali con le app originali.
- **Un impianto SolarEdge e un inverter FoxESS alla volta.** Se ne hai di più, l'app chiede quale inverter usare.
- **Il confronto tra i pannelli** c'è solo se ogni pannello ha il suo ottimizzatore SolarEdge. I pannelli si chiamano
  con la posizione che dà loro SolarEdge, come 1.0.5: l'app non sa dove sono sul tetto.
- **Ore di buio calcolate per l'Italia:** molto più a nord o a sud, la produzione all'alba e al tramonto può risultare
  imprecisa.
- **Traduzioni non riviste da madrelingua:** se una frase suona male, segnalala. Il portoghese è quello europeo.
- **I valori «in questo momento» sono indicativi**, perché i due servizi si aggiornano in momenti diversi.
- **Il risparmio è una stima sulla sola energia:** non comprende le quote fisse della bolletta né il costo
  dell'impianto.
- **L'inverter della batteria è stimato:** consuma circa 1,2 kWh al giorno anche per sé. L'app li comprende nel consumo
  e li toglie dal risparmio, perché senza impianto non li pagheresti. FoxESS non dà questo dato: la stima viene dalle
  potenze misurate su un solo impianto in 24 giorni, e con un altro inverter può cambiare.

## Problemi e suggerimenti

Apri una [segnalazione](https://github.com/gfoiani/solar-monitor/issues) indicando la versione dell'app, il modello del
telefono e cosa vedi. Le segnalazioni sono pubbliche: **non scrivere mai password, chiavi API o Site ID**, e coprili
nelle schermate.

## Per chi sviluppa

L'app è scritta in Flutter. Compilazione, test, controllo dei dati reali e pubblicazione sono spiegati in
[docs/DEVELOPMENT.md](docs/DEVELOPMENT.md); le regole del progetto sono in [AGENTS.md](AGENTS.md).

## Crediti e note

- L'accesso a SolarEdge segue il lavoro di [solaredge-web](https://github.com/Solarlibs/solaredge-web) (Apache-2.0).
- Progetto indipendente, **non affiliato a SolarEdge né a FoxESS**. I marchi appartengono ai rispettivi proprietari.
- L'app è gratuita e fornita così com'è, senza garanzie.

## Licenza

Copyright 2027 Giovanni Foiani. Il codice è distribuito con licenza [Apache 2.0](LICENSE): puoi usarlo, modificarlo e
ridistribuirlo, anche a scopo commerciale, se conservi la licenza e le [note di attribuzione](NOTICE) e segnali i file
che hai modificato.
