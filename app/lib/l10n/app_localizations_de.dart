// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get tabFavorites => 'Favoriten';

  @override
  String get tabNearby => 'In der Nähe';

  @override
  String get tabSearch => 'Suche';

  @override
  String get tabSettings => 'Einstellungen';

  @override
  String get searchHint => 'Haltestelle suchen';

  @override
  String get clear => 'Löschen';

  @override
  String get searchIntro =>
      'Gib den Namen einer Haltestelle, eines Bahnhofs oder Orts ein.';

  @override
  String get recent => 'Zuletzt gesucht';

  @override
  String get noStopsFound => 'Keine Haltestellen gefunden.';

  @override
  String get done => 'Fertig';

  @override
  String get reorder => 'Sortieren';

  @override
  String get noFavorites =>
      'Noch keine Lieblingshaltestellen.\nÖffne eine Haltestelle und tippe auf den Stern, um sie hier hinzuzufügen.';

  @override
  String get noTimetable => 'Kein Fahrplan';

  @override
  String get useOffline => 'Takto ohne Verbindung nutzen';

  @override
  String get webTimetableUnreachable =>
      'Der Fahrplan ist nicht erreichbar. Prüfe die Verbindung und lade die Seite neu.';

  @override
  String get downloadSwissTimetable =>
      'Lade den Schweizer Fahrplan (rund 30 MB) in den Einstellungen herunter.';

  @override
  String get locationOff => 'Die Ortungsdienste sind ausgeschaltet.';

  @override
  String get locationDenied =>
      'Takto darf deinen Standort nicht verwenden. Erlaube es in den Systemeinstellungen.';

  @override
  String get list => 'Liste';

  @override
  String get map => 'Karte';

  @override
  String get locateMe => 'Mein Standort';

  @override
  String get tryAgain => 'Erneut versuchen';

  @override
  String noStopsWithin(String distance) {
    return 'Keine Haltestellen im Umkreis von $distance.';
  }

  @override
  String get noStopsHint =>
      'Lade den Fahrplan herunter oder hinterlege einen API-Schlüssel in den Einstellungen.';

  @override
  String widerRadius(String near, String far) {
    return 'Nichts im Umkreis von $near; Haltestellen im Umkreis von $far.';
  }

  @override
  String get osmCredit => '© OpenStreetMap-Mitwirkende';

  @override
  String get showClockTimes => 'Uhrzeit anzeigen';

  @override
  String get showMinutes => 'Minuten anzeigen';

  @override
  String get removeFavorite => 'Aus Favoriten entfernen';

  @override
  String get addFavorite => 'Zu Favoriten hinzufügen';

  @override
  String noDeparturesHours(int hours) {
    return 'Keine Abfahrten in den nächsten $hours Stunden';
  }

  @override
  String showNextHours(int hours) {
    return 'Die nächsten $hours Stunden anzeigen';
  }

  @override
  String departuresFrom(String name) {
    return 'Abfahrten ab $name';
  }

  @override
  String get now => 'jetzt';

  @override
  String platform(String quay) {
    return 'Gl. $quay';
  }

  @override
  String bay(String quay) {
    return 'Kante $quay';
  }

  @override
  String get cancelled => 'Fällt aus';

  @override
  String get onBoard => 'An Bord';

  @override
  String get firstClass => '1. Klasse';

  @override
  String get secondClass => '2. Klasse';

  @override
  String get occupancyLow => 'Tiefe Auslastung erwartet';

  @override
  String get occupancyMedium => 'Mittlere Auslastung erwartet';

  @override
  String get occupancyHigh => 'Hohe Auslastung erwartet';

  @override
  String get live => 'Echtzeit';

  @override
  String get offlineNoRealtime => 'Offline-Fahrplan, keine Echtzeitdaten';

  @override
  String get noData => 'Keine Daten.';

  @override
  String get downloadOfflineInSettings =>
      'Lade den Offline-Fahrplan in den Einstellungen herunter.';

  @override
  String get tripUnavailable =>
      'Die Haltestellen dieser Fahrt sind nicht verfügbar.';

  @override
  String get sectionOffline => 'Offline-Fahrplan';

  @override
  String get sectionRealtime => 'Echtzeitdaten';

  @override
  String get onlyInApp => 'Nur in der App';

  @override
  String get webRealtimeHint =>
      'Die Webversion zeigt den Fahrplan. Verspätungen und Störungen gibt es nur in der App.';

  @override
  String get apiKeySetting => 'API-Schlüssel für opentransportdata.swiss';

  @override
  String get keyNotSet =>
      'Nicht gesetzt: nur der Offline-Fahrplan wird verwendet';

  @override
  String yourKey(String suffix) {
    return 'Dein Schlüssel •••$suffix';
  }

  @override
  String get builtInKey => 'Integrierter Schlüssel';

  @override
  String get liveViaServer => 'Nicht nötig: Live-Daten kommen vom Takto-Server';

  @override
  String get liveFromServer => 'Live-Daten kommen vom Takto-Server';

  @override
  String get sectionDisplay => 'Anzeige';

  @override
  String get showMinutesSetting => 'Minuten bis zur Abfahrt anzeigen';

  @override
  String get otherwiseClock => 'Sonst die Uhrzeit anzeigen';

  @override
  String get sectionAbout => 'Über';

  @override
  String get aboutText =>
      'Abfahrten im Schweizer öffentlichen Verkehr. Fahrplan- und Echtzeitdaten: opentransportdata.swiss. Karten: © OpenStreetMap-Mitwirkende.';

  @override
  String get apiKey => 'API-Schlüssel';

  @override
  String get apiKeyHelp =>
      'Erstelle einen kostenlosen Schlüssel für «OJP 2.0» auf api-manager.opentransportdata.swiss und füge ihn hier ein.';

  @override
  String get openApiManager => 'API-Manager öffnen';

  @override
  String get keyLabel => 'Schlüssel';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get save => 'Speichern';

  @override
  String downloading(int percent) {
    return 'Wird geladen… $percent %';
  }

  @override
  String packRemote(String date) {
    return 'Ganze Schweiz, gültig bis $date. Wird bei Bedarf vom Server gelesen.';
  }

  @override
  String packExpired(String date) {
    return 'Abgelaufen am $date. Bitte aktualisieren.';
  }

  @override
  String packValid(String date) {
    return 'Ganze Schweiz, gültig bis $date';
  }

  @override
  String get packNotDownloaded =>
      'Nicht heruntergeladen: wird bei Bedarf vom Server gelesen. Lade ihn herunter, um Takto ohne Verbindung zu nutzen.';

  @override
  String get packNotInstalled =>
      'Nicht installiert. Ohne ihn brauchen Abfahrten eine Verbindung.';

  @override
  String packAsOf(String date) {
    return 'Fahrplan vom $date';
  }

  @override
  String get packOfferTitle => 'Fahrplan herunterladen?';

  @override
  String get packOfferBody =>
      'Mit dem Fahrplan der ganzen Schweiz auf dem Telefon zeigt Takto Abfahrten auch ohne Verbindung. Danach hält er sich im WLAN selbst aktuell. Das geht auch später in den Einstellungen.';

  @override
  String get later => 'Später';

  @override
  String get download => 'Herunterladen';

  @override
  String get update => 'Aktualisieren';

  @override
  String withSize(String label, int mb) {
    return '$label ($mb MB)';
  }

  @override
  String get delete => 'Löschen';

  @override
  String get deleteTimetableQ => 'Offline-Fahrplan löschen?';

  @override
  String get deleteTimetableBody =>
      'Abfahrten werden dann nur noch mit Verbindung angezeigt.';

  @override
  String get checkForUpdate => 'Nach Update suchen';

  @override
  String get errApiKeyRejected =>
      'API-Schlüssel abgelehnt, prüfe ihn in den Einstellungen';

  @override
  String get errWebTimetableOnly => 'Webversion: nur Fahrplan';

  @override
  String get errNoApiKey => 'Kein API-Schlüssel: Fahrplan wird angezeigt';

  @override
  String get errNoConnectionNoPack =>
      'Keine Verbindung, und der Fahrplan ist nicht heruntergeladen';

  @override
  String get errTimeout => 'Der Server hat nicht rechtzeitig geantwortet';

  @override
  String errNoConnection(String detail) {
    return 'Keine Verbindung ($detail)';
  }

  @override
  String get errTooManyRequests =>
      'Zu viele Anfragen, versuche es in einer Minute erneut';

  @override
  String errServer(int code) {
    return 'Serverfehler $code';
  }

  @override
  String errUnreadable(String detail) {
    return 'Unlesbare Antwort: $detail';
  }

  @override
  String errPackUnreadable(String detail) {
    return 'Der installierte Fahrplan ist nicht lesbar: $detail';
  }

  @override
  String errUpdateCheck(String reason) {
    return 'Konnte nicht nach Updates suchen ($reason).';
  }

  @override
  String get noConnection => 'keine Verbindung';

  @override
  String get errChecksum => 'Prüfsumme stimmt nicht, Download beschädigt';

  @override
  String errDownload(String detail) {
    return 'Download fehlgeschlagen: $detail';
  }

  @override
  String afterArrival(String time) {
    return 'Nach deiner Ankunft um $time';
  }

  @override
  String get fromNow => 'Ab jetzt';

  @override
  String get glassSetting => 'Glas';

  @override
  String get glassClear => 'Klar';

  @override
  String get glassTinted => 'Getönt';

  @override
  String get glassFrosted => 'Milchglas';

  @override
  String get glassHint => 'Wie durchsichtig Tableiste und Knöpfe sind';

  @override
  String get pickTime => 'Datum und Zeit';

  @override
  String get timeNow => 'Jetzt';

  @override
  String departuresAt(String when) {
    return 'Abfahrten ab $when';
  }

  @override
  String moreLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'und $count weitere Linien',
      one: 'und 1 weitere Linie',
    );
    return '$_temp0';
  }

  @override
  String get featureRestaurant => 'Restaurant';

  @override
  String get featureBistro => 'Bistro';

  @override
  String get featureCatering => 'Cateringzone / Automaten';

  @override
  String get featureFamilyCoach => 'Familienwagen mit Spielplatz';

  @override
  String get featureFamilyZone => 'Familienzone ohne Spielplatz';

  @override
  String get featureQuietZone => 'Ruhezone in 1. Klasse';

  @override
  String get featureBusinessZone => 'Businesszone in 1. Klasse';

  @override
  String get featureLowFloor => 'Niederflureinstieg';

  @override
  String get featureStep => 'Kein Niederflur';

  @override
  String get featureSeatReservation => 'Platzreservierung möglich';

  @override
  String get featureSecondClassOnly => 'Nur 2. Klasse';

  @override
  String get featureWifi => 'WLAN Hotspot verfügbar';

  @override
  String get featureFreeSurf => 'Gratis-Internet mit der App SBB FreeSurf';

  @override
  String get featureBikeReservation => 'VELOS: Reservierung obligatorisch';

  @override
  String get featureBikeLimited => 'VELOS: Platzzahl eingeschränkt';

  @override
  String get featureNoBike => 'VELOS: Keine Beförderung möglich';

  @override
  String get formationTitle => 'Zugformation';

  @override
  String formationPending(String time) {
    return 'Zugformation ab $time';
  }

  @override
  String get directionOfTravel => 'Fahrtrichtung';

  @override
  String coachNumber(String number) {
    return 'Wagen $number';
  }

  @override
  String coachesTo(String range, String destination) {
    return 'Wagen $range nach $destination';
  }

  @override
  String get coachClosed => 'geschlossen';

  @override
  String get coachRestaurant => 'Restaurant';

  @override
  String get coachFamily => 'Familienwagen';

  @override
  String get coachSleeper => 'Schlafwagen';

  @override
  String get coachCouchette => 'Liegewagen';

  @override
  String get coachNoSeats => 'ohne Sitzplätze';

  @override
  String get coachLocomotive => 'Lokomotive';

  @override
  String get offerWheelchair => 'Rollstuhlplätze';

  @override
  String get offerStroller => 'Platz für Kinderwagen';

  @override
  String get offerFamily => 'Familienzone';

  @override
  String get offerBusiness => 'Businesszone';

  @override
  String get offerBicycle => 'Velos';

  @override
  String get offerBicycleReservation => 'Velos, Reservation obligatorisch';

  @override
  String get offerLowFloor => 'Niederflureinstieg';

  @override
  String get allCoaches => 'Alle Wagen';

  @override
  String get departures => 'Abfahrt';

  @override
  String get arrivals => 'Ankunft';

  @override
  String arrivalFrom(String origin) {
    return 'von $origin';
  }

  @override
  String get nowArriving => 'jetzt';

  @override
  String arrivalsAt(String when) {
    return 'Ankünfte ab $when';
  }

  @override
  String noArrivalsHours(int hours) {
    return 'Keine Ankünfte in den nächsten $hours Stunden';
  }

  @override
  String get arrivalsNeedLive => 'Ankünfte gibt es hier nur mit Echtzeitdaten.';

  @override
  String continuesAs(String line, String destination) {
    return 'Fährt weiter als $line nach $destination';
  }

  @override
  String get timetableAsPdf => 'Fahrplan als PDF';

  @override
  String get chooseDirection => 'Richtung wählen';

  @override
  String towards(String destination) {
    return 'Richtung $destination';
  }

  @override
  String towardsVia(String destination, String stop) {
    return 'Richtung $destination über $stop';
  }

  @override
  String get noTimetableForLine =>
      'Für diese Linie wurde kein Fahrplan gefunden.';

  @override
  String timetablePeriod(String from, String to) {
    return 'Fahrplan $from – $to';
  }

  @override
  String get mondayToFriday => 'Montag–Freitag';

  @override
  String get saturday => 'Samstag';

  @override
  String get sundayAndHolidays => 'Sonn- und Feiertage';

  @override
  String onlyDays(String days) {
    return 'nur $days';
  }

  @override
  String onlyTo(String destination) {
    return 'nach $destination';
  }

  @override
  String daysLikeSunday(String dates) {
    return 'Als Sonntage gelten zusätzlich: $dates';
  }

  @override
  String daysLikeSaturday(String dates) {
    return 'Als Samstage gelten zusätzlich: $dates';
  }

  @override
  String daysSpecial(String dates) {
    return 'Abweichender Fahrplan am: $dates';
  }

  @override
  String pdfFooter(String date) {
    return 'Planmässige Zeiten, ohne Gewähr. Daten: opentransportdata.swiss. Erstellt mit Takto am $date.';
  }

  @override
  String stopsSelected(int shown, int all) {
    return '$shown von $all Halten dargestellt; gestrichelt: ausgelassene Halte.';
  }

  @override
  String daysWithout(String dates) {
    return 'Kein Betrieb am: $dates';
  }

  @override
  String otherTimetableFrom(String date) {
    return 'Ab $date gilt ein anderer Fahrplan.';
  }

  @override
  String get sharePdf => 'Teilen';

  @override
  String get printPdf => 'Drucken';

  @override
  String get downloadPdf => 'Herunterladen';

  @override
  String get openPdf => 'Im PDF-Programm öffnen';

  @override
  String get chooseStop => 'Wähle links eine Haltestelle.';

  @override
  String get noPdfPreview =>
      'Hier ist keine Vorschau möglich. Oben rechts kannst du das PDF trotzdem exportieren.';

  @override
  String viaStops(String stops) {
    return 'über $stops';
  }

  @override
  String withoutStops(String stops) {
    return 'ohne Halt: $stops';
  }
}
