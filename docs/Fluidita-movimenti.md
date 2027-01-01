# Spike Forever · Continuità dei movimenti

**Prova locale sulla versione 0.112.0 · 30 dicembre 2026**

Il lavoro riguarda i dodici giocatori in campo. Per provarlo si avvia `Avvia Spike Forever.cmd` nella cartella del gioco principale. Il lanciatore apre il progetto Godot locale. Non occorre installare una patch. Non ho pubblicato su GitHub, cambiato versione, aggiornato gli asset di gioco, modificato il database o aperto le carriere personali. Le prove usano cartelle dati separate.

## Come guardare il confronto

[Prima e dopo affiancati](Fluidita-confronto.mp4) · [Solo il nuovo scambio, campo intero](Fluidita-scambio.mp4)

Nel filmato affiancato le due viste hanno lo stesso punto di ripresa e la stessa scala. La rotazione delle pubblicità può differire fra due avvii. La parte iniziale conserva il ritmo di gioco. Le ripetizioni ingrandiscono esattamente la stessa zona in entrambi i riquadri e ripetono i fotogrammi a metà velocità. Nessuna interpolazione video, nessun audio e nessun fotogramma generato artificialmente. Le registrazioni sono state prodotte dal gioco, con il tabellone e gli altri pannelli 2D nascosti per il confronto.

| Da | Cosa osservare |
| --- | --- |
| 0 s | L'intero scambio. Guardare anche i giocatori lontani dalla palla, specialmente quando cambiano compito. |
| 19,2 s | Il centrale arretra e si apre per saltare. Confrontare il piede che ruota e la posizione delle spalle nel cambio di fronte. |
| 23,6 s | Il giocatore blu in seconda linea rallenta e riparte. Guardare il ginocchio e il piede di appoggio. |
| 27 s | Attacco e muro. Confrontare il passaggio dal passo incrociato alle mani sopra la rete. |
| 30,6 s | Tuffo, compagno di copertura sulla destra e ritorno in appoggio. |

## Cosa ho osservato nel riferimento

Il file fornito è `snaptik_7724849234381524237_v3.mp4`, circa 75 secondi, 1280 × 720, 30 fps. Contiene più inquadrature e tagli di montaggio. Ho controllato l'intera sequenza per campioni e le azioni significative a intervalli ravvicinati. Tre passaggi spiegano bene il risultato cercato.

- **8,6–10,5 s**. Mentre il difensore rosso va a terra, i compagni hanno già cambiato orientamento. Il suo recupero continua durante l'azione successiva.
- **11–16 s**. Nell'inseguimento verso il fondo, il busto comincia a preparare il tocco mentre i piedi completano la corsa.
- **41,1–43,1 s**. Il numero 14 blu accompagna la rincorsa con le braccia, si solleva intorno a 41,6 s, arriva alla palla intorno a 42 s e assorbe l'atterraggio intorno a 42,4 s. Il numero 9 si rialza con un ritmo diverso. I tempi sono approssimativi.

La caratteristica più utile è la sovrapposizione delle azioni. L'atleta completa un gesto con una parte del corpo mentre l'altra si prepara già al successivo. Il filmato non permette di stabilire il motore, la tecnica di animazione, gli fps reali o la latenza ai comandi dell'altro gioco. Ho usato gli esempi per orientare la soluzione senza trasferire pose, file o sequenze dall'altro titolo.

## Perché il movimento sembrava spezzato

Nel gioco c'erano già animazioni dettagliate e interpolazione della posizione fra i passi della simulazione. La discontinuità era misurabile anche sulla posizione delle articolazioni in una prova a cadenza fissa. Bastava cambiare stato mentre una transizione era ancora in corso, riavviare la posa di attesa, perdere il piede portante o azzerare l'intervento delle mani. La posa risultante poteva spostarsi di decine di centimetri nell'arco di un fotogramma. Aumentare soltanto la frequenza di disegno avrebbe lasciato quei salti nelle pose.

## Cosa cambia nel gioco

| Situazione | Intervento |
| --- | --- |
| Un gesto ne interrompe un altro | Il sistema conserva le ultime due pose composte, prima delle correzioni di mani e piedi. Riparte dalla posa corrente con una parte della velocità di rotazione di ogni articolazione. La spinta si esaurisce nel tempo e resta limitata. Solo la radice e il bacino ereditano traslazione, per preservare le lunghezze degli arti. |
| Attesa, cammino e corsa | La posa di attesa mantiene il tempo del giocatore. La velocità necessaria per iniziare a camminare è diversa da quella per fermarsi. Un breve rallentamento fra due direzioni non inserisce un fermo immagine. Sguardo, torace e carico sui due piedi evolvono con tempi diversi. |
| Scatti, passo incrociato e cambi di lato | La nuova falcata parte da una delle dodici fasi campionate in base a piedi, ginocchia, appoggio e direzione. La fine del ciclo si raccorda con l'inizio già in movimento. Il movimento opposto di spalle e braccia segue la separazione reale dei piedi in avanti e indietro. |
| Preparazione alla ricezione e ritorno alla corsa | Il carico difensivo attraversa i cambi di passo. In uscita da un bagher basso rimane più tempo per risalire. Il contributo delle gambe torna gradualmente mentre le braccia completano il gesto. Il tuffo mantiene i primi 210 ms di assorbimento prima dell'aiuto alla risalita. |
| Rincorsa e stacco | Il trasferimento dalle braccia arretrate all'attacco di banda inizia durante l'ultimo appoggio. Il centrale può orientarsi verso la rete prima che scatti la finta. Se la finta viene annullata, il caricamento si spegne dalla posa raggiunta. |
| Muro, mani e impatto | Un comando di muro può arrivare quando il giocatore è ancora in passo incrociato. L'allineamento visivo delle mani entra progressivamente. La posa esatta resta disponibile al momento del contatto. Anche dopo un tentativo fallito, le mani hanno un breve rilascio. |
| Frenata e atterraggio | Il bacino assorbe la discesa in base al piede che arriva per primo e alla velocità verticale. Il peso passa dalla gamba portante al passo successivo. La caviglia è corretta in coordinate del campo prima del vincolo finale del piede. Il ginocchio mantiene il verso di piegamento. |
| Nuova azione e replay | Al riposizionamento discontinuo si azzera la memoria visiva dello scambio precedente. I rientri continui di Diventa un Mito conservano il movimento. Il campionamento istantaneo usato per il contatto evita una seconda scrittura a video nello stesso fotogramma. |

## Misure prima e dopo

Ho registrato la posizione nello spazio di otto articolazioni per ciascuno dei dodici giocatori tramite lo scheletro effettivamente disegnato. Il campione principale copre 29 secondi, 1.740 fotogrammi a 60 Hz, con fisica a 120 Hz e seme 40001. Comprende due scambi, il secondo è quello mostrato nel video. Sono stati registrati 16 contatti e 25 cambi di fase.

Per ogni articolazione ho calcolato la velocità fra fotogrammi consecutivi e poi la dimensione della sua variazione, in m/s. Ho preso i due fotogrammi prima e i nove a partire da ogni cambio di animazione, unendo le finestre delle due versioni. Il confronto usa gli stessi 7.105 campioni giocatore-fotogramma da entrambe le parti, escludendo il passaggio a un altro scambio. Un movimento con un cambio improvviso di direzione o velocità produce un valore alto. Il 95° percentile è la soglia al di sotto della quale cade il 95% delle misure.

| Articolazioni | Prima, m/s | Dopo, m/s | Riduzione del 95° percentile |
| --- | ---: | ---: | ---: |
| Bacino | 1,666 | 0,506 | 69,6% |
| Testa | 3,205 | 1,158 | 63,9% |
| Mani | 4,212 | 2,441 | 42,1% |
| Piedi | 6,332 | 2,253 | 64,4% |
| Ginocchia | 4,470 | 1,651 | 63,1% |
| **Tutte insieme** | **4,652** | **1,899** | **59,2%** |

**Come interpretarlo.** Il numero misura la bruschezza dei movimenti nelle transizioni di questa prova. Non è una percentuale di realismo, un aumento degli fps o una garanzia per tutte le partite. Un colpo esplosivo o una caduta possono produrre un picco legittimo. Nelle finestre confrontate i campioni oltre 2 m/s scendono da 9.352 a 2.554. Su tutta la prova i cambi di stato passano da 709 a 641. Il percorso al suolo complessivo dei giocatori resta di circa 343 metri in entrambi i casi.

**Due casi controllati da vicino.** In un secondo scenario con seme 194260, fra i fotogrammi 746 e 747 il dislivello della testa del giocatore indice 5 è passato da 28,1 a 5,2 cm. La discesa continua nei fotogrammi seguenti. Durante il cambio di fronte del centrale, fra i fotogrammi 724 e 728, lo spostamento massimo in un singolo passo di campionamento fra le otto articolazioni dell'indice 7 scende da 71,7 a 10,2 cm. Il suo orientamento logico cambia ancora di circa 130° in un istante. Il corpo visibile anticipa e accompagna quella svolta.

**Palla e spostamenti.** Nel campione da 29 secondi le fasi coincidono fotogramma per fotogramma e, fuori dalla fase di battuta, le coordinate registrate della palla sono identiche. Durante la preparazione alla battuta la palla segue la mano. In quel tratto ho misurato una differenza massima di 36,4 cm fra le due versioni, subito dopo il riposizionamento. Le posizioni al suolo dei giocatori differiscono fino a 2,43 cm durante l'azione. Le coperture leggono anche la posizione delle mani. La simulazione non è quindi identica in ogni coordinata. Non ho cambiato formule di volo, regole, comandi o tempi della barra.

## Verifiche e problemi emersi

- **Corrispondenza fra posa e scheletro.** Su 64 contatti, con destri e mancini, otto azioni e frequenze di 30, 60, 120 e 144 Hz, i 4.736 confronti su mani e piedi hanno dato zero errori oltre soglia. Lo scarto massimo fra la posa di riferimento e la rappresentazione è circa 0,0011 mm. Questa misura riguarda lo scheletro. La distanza dalla palla è un controllo separato.
- **Scambio lungo.** La simulazione di 16 punti ha registrato 233 contatti, uno scambio massimo di 61 tocchi e 69 salti a muro. La distanza massima mano-palla registrata dal test del gioco è 15,21 cm su una soglia di 18 cm. Il valore della versione di partenza è lo stesso. L'obiettivo successivo è ridurre lo scarto nei tocchi al limite.
- **Falso doppio salto.** Due stacchi dello stesso atleta a 31,275 e 42,4 secondi, in due scambi diversi, venivano associati allo stesso attacco. Il problema è stato riprodotto anche sul codice di partenza. Ho aggiunto l'identificativo dello scambio al registro e associato la lettura anticipata durante l'alzata all'attacco in preparazione. Il controllo continua a rifiutare i doppioni reali. Nessun doppione rilevato dopo la correzione. La logica di comando del muro è invariata.
- **Ritardo alle braccia.** Smorzare tutta la rincorsa ha prodotto oltre 9° di ritardo nel test sintetico. Ho limitato l'intervento alle rotazioni più rapide prima dello stacco. Il massimo nel test finale è inferiore a 5,4° a 30, 60, 120 e 240 Hz, sotto la soglia di 6°. Nella prova a intervalli irregolari il picco è circa 3°.
- **Animazioni native.** Il test confrontava alcune pose già corrette per la statura con pose grezze. Ora confronta prima le pose grezze, poi le pose corrette di entrambi i percorsi. La tolleranza di 0,2 mm per il salto è invariata. Sono passati 8.408 controlli.
- **Registrazione.** Una cattura si è fermata al fotogramma 91. Ho aggiunto al solo strumento di prova una modalità che richiede esplicitamente il disegno fuori schermo. Ho controllato la sequenza finale e ricodificato entrambi i filmati a partire dalla versione definitiva. Questo episodio non dimostra uno stallo in partita.
- **Esito dei test mirati.** Superati Motion112, SkinMotion112, MotionContinuity, DefenseFlow, NativeAnimation, PoseContinuity110, Movement, AvatarMotion, Replay65, MiddleRead100 e MatchMotion. Il controllo replay include ripristino di stato e pose. I 30 colpi del gruppo MatchMotion erano già disponibili nel gioco.

### Verifiche più ampie rimaste aperte

- **MiddleDecoy.** Il test presume una finta del centrale per ogni buona alzata in banda. Fallisce anche sulla versione precedente. Il gioco può rinunciare alla finta se il centrale non raggiunge la posizione in tempo. Serve distinguere nella prova il percorso libero dal percorso ostruito.
- **LegendGameplay73.** Le stesse 13 verifiche su 322 falliscono sia prima sia dopo. Riguardano la scelta dell'attaccante controllato, la precarica e la variante d'attacco. Il controllo del rientro continuo fra punti in questa prova passa. Non ho modificato le assegnazioni di Diventa un Mito.
- **TacticalMotion.** Il test isolato della tattica si interrompe con una verifica sul bersaglio di corsa e con dati simulati incompleti, fra cui il contatore dei colpi e il metodo della posizione di contatto. La sua stampa finale di successo non è attendibile. Non ho utilizzato quel risultato come prova di fluidità.
- Restano avvisi dell'ambiente sui certificati durante le prove senza finestra e sul caricamento di immagini in caso di esportazione. Il confronto è stato effettuato sul progetto locale. Non ho verificato un pacchetto esportato, un'intera partita fra due PC online, una sessione su MSI Claw o tutte le combinazioni dei campionati.

## Prestazioni e margine di miglioramento

Nel confronto consecutivo senza finestra, con gli stessi strati visivi attivi e senza salvare le immagini, l'aggiornamento delle pose dei dodici atleti ha richiesto **5,205 → 5,304 ms** in mediana e **6,799 → 7,232 ms** al 95° percentile. Il costo cresce di circa 0,10 ms nella mediana e 0,43 ms nella coda. La riduzione del 59,2% nelle variazioni di velocità è stata confermata anche da questa seconda coppia di esecuzioni.

Il cronometro include gli aggiornamenti di presentazione dei giocatori. Esclude il resto della simulazione e il disegno dell'arena da parte della GPU. Nella cattura con Godot 4.5.1, Vulkan Forward+ e RTX 5080, le mediane erano 5,310 e 6,733 ms, ma la seconda registrazione ha usato il disegno esplicito fuori schermo. Per confrontare i costi preferisco le due esecuzioni consecutive con lo stesso metodo. Una simulazione con 144 presentazioni al secondo ha completato 2.160 campioni per atleta senza coordinate non valide. Non ho misurato 144 fps costanti sul monitor.

Ho contenuto il lavoro aggiuntivo memorizzando le dodici fasi di appoggio per ogni ciclo e combinando la correzione del peso con il vincolo finale del piede. Il piede può ancora scivolare quando la gamba arriva a fine estensione. Nei campioni con peso di vincolo sopra il 96% per due fotogrammi, il 95° percentile della velocità orizzontale del piede scende da 1,645 a 1,301 m/s. La mediana passa da 0,001 a 0,004 m/s. I casi difficili meritano ancora lavoro.

## Scelte tecniche e prossimi passi

**Terrei Godot per la prossima fase.** I difetti principali erano già visibili nelle coordinate dello scheletro. Un cambio di renderer lascerebbe aperte la scelta dell'appoggio e la gestione delle fasi. Né un motore diverso né la generazione di fotogrammi correggono da soli una mano che cambia bersaglio all'improvviso. In questa revisione ho conservato lo scheletro e le animazioni dei colpi esistenti. Ho evitato di rallentare uniformemente i gesti o di far dipendere la posizione di gioco dallo spostamento contenuto nelle clip, che richiederebbe di ritarare distanze, controllo manuale e rete.

1. **Ultimi appoggi e cambi di direzione.** Partirei dai casi con la maggiore velocità residua del piede e annoterei in Blender tallone, avampiede e istante di distacco. Aggiungerei una correzione del bacino guidata dal piede portante quando il passo successivo è troppo lungo. Controllerei il risultato da dietro e di lato.
2. **Recuperi difficili.** Riprenderei con due camere sincronizzate uno scatto di due passi, una frenata incrociata, un bagher laterale, una caduta su un fianco e la ripartenza in direzione opposta. Servono soprattutto gli istanti prima e dopo il colpo. Blender basta per ripulire i movimenti e marcare gli appoggi. Un sistema di motion capture è utile se si vogliono molte combinazioni di questi passaggi.
3. **Scelta del passo in anticipo.** Una volta annotate quelle fasi, si può confrontare la postura corrente con brevi sequenze candidate in base a velocità, direzione, piede portante e tempo all'intervento. Va provato prima sulle corse senza palla per mantenere l'esattezza dei colpi.
4. **Cadenza sul PC reale.** Userei il profiler di Godot e una traccia di PresentMon per misurare l'intervallo fra fotogrammi consegnati al monitor, compresi i picchi dopo un punto, con il pubblico attivo e durante i replay. A 144 Hz il tempo disponibile per un fotogramma è circa 6,94 ms. Se il calcolo delle pose risulta dominante, conviene spostare le sole operazioni ripetitive sulle trasformazioni delle ossa in una GDExtension C++ dopo averle misurate, mantenendo gli stessi test.
5. **Prova fra due PC.** Controllerei il ritorno dal muro, gli inseguimenti fuori campo e i tocchi ravvicinati sul client con latenza variabile. Servono una registrazione sincronizzata delle due viste e un confronto degli eventi. È il controllo più utile prima di una pubblicazione.

## File e ripetibilità

- `src/avatar.gd` coordina le pose, le entrate e uscite, i contatti e i piedi.
- `src/motion_transition.gd`, `src/stride_cycle.gd` e `src/court_balance.gd` gestiscono rispettivamente continuità, fase del passo e peso.
- `src/defense_flow.gd`, `src/visual_body_motion.gd` e `src/visual_pose_continuity.gd` gestiscono postura difensiva, movimenti secondari e rotazioni visibili.
- `src/main.gd` gestisce la pulizia dello stato visivo fra scambi e la correzione del registro dei salti.
- `tools/Test-NativeAnimation.gd` confronta separatamente posa originale e posa corretta. `tools/Audit-PlayerFlow.gd` registra le articolazioni e `tools/Measure-PlayerFlow.py` confronta le tracce.
- Dalla cartella del gioco, il comando `tools\python311\python.exe tools\Measure-PlayerFlow.py 60 lungoA campo60 --check` ripete il confronto delle tracce conservate in `.tmp/flow`. Il controllo segnala fasi diverse, coordinate non valide, un peggioramento del 95° percentile o una differenza della palla superiore a 1 mm fuori dalla battuta. Le copie di partenza dei file principali sono in `.tmp/flow/baseline`. I dati dei test sono locali e non servono per giocare.
