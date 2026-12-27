// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get tabFavorites => 'Preferiti';

  @override
  String get tabNearby => 'Nelle vicinanze';

  @override
  String get tabSearch => 'Cerca';

  @override
  String get tabSettings => 'Impostazioni';

  @override
  String get searchHint => 'Cerca una fermata';

  @override
  String get clear => 'Cancella';

  @override
  String get searchIntro =>
      'Digita il nome di una fermata, di una stazione o di un luogo.';

  @override
  String get recent => 'Recenti';

  @override
  String get noStopsFound => 'Nessuna fermata trovata.';

  @override
  String get done => 'Fine';

  @override
  String get reorder => 'Riordina';

  @override
  String get noFavorites =>
      'Ancora nessuna fermata preferita.\nApri una fermata e tocca la stella per aggiungerla qui.';

  @override
  String get noTimetable => 'Nessun orario';

  @override
  String get useOffline => 'Usa Takto senza connessione';

  @override
  String get webTimetableUnreachable =>
      'L’orario non è raggiungibile. Controlla la connessione e ricarica la pagina.';

  @override
  String get downloadSwissTimetable =>
      'Scarica l’orario svizzero (circa 30 MB) nelle impostazioni.';

  @override
  String get locationOff => 'I servizi di localizzazione sono disattivati.';

  @override
  String get locationDenied =>
      'Takto non può usare la tua posizione. Consentilo nelle impostazioni di sistema.';

  @override
  String get list => 'Elenco';

  @override
  String get map => 'Mappa';

  @override
  String get locateMe => 'Localizzami';

  @override
  String get tryAgain => 'Riprova';

  @override
  String noStopsWithin(String distance) {
    return 'Nessuna fermata entro $distance.';
  }

  @override
  String get noStopsHint =>
      'Scarica l’orario o inserisci una chiave API nelle impostazioni.';

  @override
  String widerRadius(String near, String far) {
    return 'Niente entro $near; fermate entro $far.';
  }

  @override
  String get osmCredit => '© Collaboratori di OpenStreetMap';

  @override
  String get showClockTimes => 'Mostra l’orario';

  @override
  String get showMinutes => 'Mostra i minuti';

  @override
  String get removeFavorite => 'Rimuovi dai preferiti';

  @override
  String get addFavorite => 'Aggiungi ai preferiti';

  @override
  String noDeparturesHours(int hours) {
    return 'Nessuna partenza nelle prossime $hours ore';
  }

  @override
  String showNextHours(int hours) {
    return 'Mostra le prossime $hours ore';
  }

  @override
  String departuresFrom(String name) {
    return 'Partenze da $name';
  }

  @override
  String get now => 'ora';

  @override
  String platform(String quay) {
    return 'Bin. $quay';
  }

  @override
  String bay(String quay) {
    return 'Corsia $quay';
  }

  @override
  String get cancelled => 'Soppresso';

  @override
  String get onBoard => 'A bordo';

  @override
  String get firstClass => '1a classe';

  @override
  String get secondClass => '2a classe';

  @override
  String get occupancyLow => 'Bassa affluenza prevista';

  @override
  String get occupancyMedium => 'Media affluenza prevista';

  @override
  String get occupancyHigh => 'Forte affluenza prevista';

  @override
  String get live => 'Tempo reale';

  @override
  String get offlineNoRealtime => 'Orario offline, senza dati in tempo reale';

  @override
  String get noData => 'Nessun dato.';

  @override
  String get downloadOfflineInSettings =>
      'Scarica l’orario offline nelle impostazioni.';

  @override
  String get tripUnavailable =>
      'Le fermate di questa corsa non sono disponibili.';

  @override
  String get sectionOffline => 'Orario offline';

  @override
  String get sectionRealtime => 'Dati in tempo reale';

  @override
  String get onlyInApp => 'Solo nell’app';

  @override
  String get webRealtimeHint =>
      'La versione web mostra l’orario. Ritardi e perturbazioni richiedono l’app.';

  @override
  String get apiKeySetting => 'Chiave API opentransportdata.swiss';

  @override
  String get keyNotSet => 'Non impostata: viene usato solo l’orario offline';

  @override
  String yourKey(String suffix) {
    return 'La tua chiave •••$suffix';
  }

  @override
  String get builtInKey => 'Chiave integrata';

  @override
  String get liveViaServer =>
      'Non necessaria: i dati in tempo reale arrivano dal server Takto';

  @override
  String get liveFromServer =>
      'I dati in tempo reale arrivano dal server Takto';

  @override
  String get sectionDisplay => 'Visualizzazione';

  @override
  String get showMinutesSetting => 'Mostra i minuti alla partenza';

  @override
  String get otherwiseClock => 'Altrimenti mostra l’orario';

  @override
  String get sectionAbout => 'Informazioni';

  @override
  String get aboutText =>
      'Partenze dei trasporti pubblici svizzeri. Orari e dati in tempo reale: opentransportdata.swiss. Mappe: © collaboratori di OpenStreetMap.';

  @override
  String get apiKey => 'Chiave API';

  @override
  String get apiKeyHelp =>
      'Crea una chiave gratuita per «OJP 2.0» su api-manager.opentransportdata.swiss e incollala qui.';

  @override
  String get openApiManager => 'Apri l’API Manager';

  @override
  String get keyLabel => 'Chiave';

  @override
  String get cancel => 'Annulla';

  @override
  String get save => 'Salva';

  @override
  String downloading(int percent) {
    return 'Download… $percent %';
  }

  @override
  String packRemote(String date) {
    return 'Tutta la Svizzera, valido fino al $date. Letto dal server quando serve.';
  }

  @override
  String packExpired(String date) {
    return 'Scaduto il $date. Aggiornalo.';
  }

  @override
  String packValid(String date) {
    return 'Tutta la Svizzera, valido fino al $date';
  }

  @override
  String get packNotDownloaded =>
      'Non scaricato: letto dal server quando serve. Scaricalo per usare Takto senza connessione.';

  @override
  String get packNotInstalled =>
      'Non installato. Senza, le partenze richiedono una connessione.';

  @override
  String packAsOf(String date) {
    return 'Orario del $date';
  }

  @override
  String get packOfferTitle => 'Scaricare l\'orario?';

  @override
  String get packOfferBody =>
      'Con l\'orario di tutta la Svizzera sul telefono, Takto mostra le partenze anche senza connessione. Poi si mantiene aggiornato da solo in Wi-Fi. Potete farlo anche più tardi nelle impostazioni.';

  @override
  String get later => 'Più tardi';

  @override
  String get download => 'Scarica';

  @override
  String get update => 'Aggiorna';

  @override
  String withSize(String label, int mb) {
    return '$label ($mb MB)';
  }

  @override
  String get delete => 'Elimina';

  @override
  String get deleteTimetableQ => 'Eliminare l’orario offline?';

  @override
  String get deleteTimetableBody =>
      'Le partenze saranno poi mostrate solo con una connessione.';

  @override
  String get checkForUpdate => 'Cerca aggiornamenti';

  @override
  String get errApiKeyRejected =>
      'Chiave API rifiutata, controllala nelle impostazioni';

  @override
  String get errWebTimetableOnly => 'Versione web: solo orario';

  @override
  String get errNoApiKey => 'Nessuna chiave API: viene mostrato l’orario';

  @override
  String get errNoConnectionNoPack =>
      'Nessuna connessione e l’orario non è scaricato';

  @override
  String get errTimeout => 'Il server non ha risposto in tempo';

  @override
  String errNoConnection(String detail) {
    return 'Nessuna connessione ($detail)';
  }

  @override
  String get errTooManyRequests => 'Troppe richieste, riprova tra un minuto';

  @override
  String errServer(int code) {
    return 'Errore del server $code';
  }

  @override
  String errUnreadable(String detail) {
    return 'Risposta illeggibile: $detail';
  }

  @override
  String errPackUnreadable(String detail) {
    return 'L’orario installato non è leggibile: $detail';
  }

  @override
  String errUpdateCheck(String reason) {
    return 'Impossibile cercare aggiornamenti ($reason).';
  }

  @override
  String get noConnection => 'nessuna connessione';

  @override
  String get errChecksum => 'checksum errato, download danneggiato';

  @override
  String errDownload(String detail) {
    return 'Download non riuscito: $detail';
  }

  @override
  String afterArrival(String time) {
    return 'Dopo il tuo arrivo alle $time';
  }

  @override
  String get fromNow => 'Da adesso';

  @override
  String get glassSetting => 'Vetro';

  @override
  String get glassClear => 'Trasparente';

  @override
  String get glassTinted => 'Colorato';

  @override
  String get glassFrosted => 'Smerigliato';

  @override
  String get glassHint =>
      'Quanto sono trasparenti barra delle schede e pulsanti';

  @override
  String get pickTime => 'Data e ora';

  @override
  String get timeNow => 'Adesso';

  @override
  String departuresAt(String when) {
    return 'Partenze dalle $when';
  }

  @override
  String moreLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'e altre $count linee',
      one: 'e 1 altra linea',
    );
    return '$_temp0';
  }

  @override
  String get featureRestaurant => 'Ristorante';

  @override
  String get featureBistro => 'Bistro';

  @override
  String get featureCatering => 'Zona catering / Distributore';

  @override
  String get featureFamilyCoach => 'Carrozza famiglia con compartimento giochi';

  @override
  String get featureFamilyZone => 'Zona famiglia senza compartimento giochi';

  @override
  String get featureQuietZone => 'Zona silenzio in 1ª classe';

  @override
  String get featureBusinessZone => 'Zona business in 1ª classe';

  @override
  String get featureLowFloor => 'Accesso a pianale ribassato';

  @override
  String get featureStep => 'Accesso con gradino';

  @override
  String get featureSeatReservation => 'Prenotazione del posto possibile';

  @override
  String get featureSecondClassOnly => 'Solo 2ª classe';

  @override
  String get featureWifi => 'Hotspot WiFi disponibile';

  @override
  String get featureFreeSurf =>
      'Connessione Internet gratuita con l\'app FreeSurf FFS';

  @override
  String get featureBikeReservation => 'BICICLETTE: prenotazione obbligatoria';

  @override
  String get featureBikeLimited => 'BICICLETTE: numero limitato di posti';

  @override
  String get featureNoBike => 'BICICLETTE: trasporto non possibile';

  @override
  String get formationTitle => 'Composizione del treno';

  @override
  String formationPending(String time) {
    return 'Composizione del treno dalle $time';
  }

  @override
  String get directionOfTravel => 'Senso di marcia';

  @override
  String coachNumber(String number) {
    return 'Carrozza $number';
  }

  @override
  String coachesTo(String range, String destination) {
    return 'Carrozze $range per $destination';
  }

  @override
  String get coachClosed => 'chiusa';

  @override
  String get coachRestaurant => 'carrozza ristorante';

  @override
  String get coachFamily => 'carrozza famiglia';

  @override
  String get coachSleeper => 'vagone letto';

  @override
  String get coachCouchette => 'carrozza cuccette';

  @override
  String get coachNoSeats => 'senza posti a sedere';

  @override
  String get coachLocomotive => 'locomotiva';

  @override
  String get offerWheelchair => 'posti per sedie a rotelle';

  @override
  String get offerStroller => 'spazio per passeggini';

  @override
  String get offerFamily => 'zona famiglia';

  @override
  String get offerBusiness => 'zona business';

  @override
  String get offerBicycle => 'biciclette';

  @override
  String get offerBicycleReservation => 'biciclette, prenotazione obbligatoria';

  @override
  String get offerLowFloor => 'accesso a pianale ribassato';

  @override
  String get allCoaches => 'Tutte le carrozze';

  @override
  String get departures => 'Partenza';

  @override
  String get arrivals => 'Arrivo';

  @override
  String arrivalFrom(String origin) {
    return 'da $origin';
  }

  @override
  String get nowArriving => 'ora';

  @override
  String arrivalsAt(String when) {
    return 'Arrivi dalle $when';
  }

  @override
  String noArrivalsHours(int hours) {
    return 'Nessun arrivo nelle prossime $hours ore';
  }

  @override
  String get arrivalsNeedLive =>
      'Qui gli arrivi richiedono i dati in tempo reale.';

  @override
  String continuesAs(String line, String destination) {
    return 'Prosegue come $line per $destination';
  }

  @override
  String get timetableAsPdf => 'Orario in PDF';

  @override
  String get chooseDirection => 'Scegli la direzione';

  @override
  String towards(String destination) {
    return 'Direzione $destination';
  }

  @override
  String towardsVia(String destination, String stop) {
    return 'Direzione $destination via $stop';
  }

  @override
  String get noTimetableForLine => 'Nessun orario trovato per questa linea.';

  @override
  String timetablePeriod(String from, String to) {
    return 'Orario $from – $to';
  }

  @override
  String get mondayToFriday => 'Lunedì–venerdì';

  @override
  String get saturday => 'Sabato';

  @override
  String get sundayAndHolidays => 'Domeniche e giorni festivi';

  @override
  String onlyDays(String days) {
    return 'solo $days';
  }

  @override
  String onlyTo(String destination) {
    return 'per $destination';
  }

  @override
  String daysLikeSunday(String dates) {
    return 'Circolano anche come la domenica: $dates';
  }

  @override
  String daysLikeSaturday(String dates) {
    return 'Circolano anche come il sabato: $dates';
  }

  @override
  String daysSpecial(String dates) {
    return 'Orario diverso nei giorni: $dates';
  }

  @override
  String pdfFooter(String date) {
    return 'Orari previsti, senza garanzia. Dati: opentransportdata.swiss. Creato con Takto il $date.';
  }

  @override
  String stopsSelected(int shown, int all) {
    return '$shown fermate su $all rappresentate; tratteggiato: fermate omesse.';
  }

  @override
  String daysWithout(String dates) {
    return 'Nessun servizio nei giorni: $dates';
  }

  @override
  String otherTimetableFrom(String date) {
    return 'Dal $date vale un altro orario.';
  }

  @override
  String get sharePdf => 'Condividi';

  @override
  String get printPdf => 'Stampa';

  @override
  String get downloadPdf => 'Scarica';

  @override
  String get openPdf => 'Apri nel lettore PDF';

  @override
  String get chooseStop => 'Scegli una fermata a sinistra.';

  @override
  String get noPdfPreview =>
      'Anteprima non disponibile qui. Puoi comunque esportare il PDF in alto a destra.';

  @override
  String viaStops(String stops) {
    return 'via $stops';
  }

  @override
  String withoutStops(String stops) {
    return 'senza fermata: $stops';
  }
}
