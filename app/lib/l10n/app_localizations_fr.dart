// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get tabFavorites => 'Favoris';

  @override
  String get tabNearby => 'À proximité';

  @override
  String get tabSearch => 'Recherche';

  @override
  String get tabSettings => 'Réglages';

  @override
  String get searchHint => 'Rechercher un arrêt';

  @override
  String get clear => 'Effacer';

  @override
  String get searchIntro =>
      'Saisissez le nom d’un arrêt, d’une gare ou d’un lieu.';

  @override
  String get recent => 'Récents';

  @override
  String get noStopsFound => 'Aucun arrêt trouvé.';

  @override
  String get done => 'Terminé';

  @override
  String get reorder => 'Réorganiser';

  @override
  String get noFavorites =>
      'Aucun arrêt favori pour l’instant.\nOuvrez un arrêt et touchez l’étoile pour l’ajouter ici.';

  @override
  String get noTimetable => 'Pas d’horaire';

  @override
  String get useOffline => 'Utiliser Takto sans connexion';

  @override
  String get webTimetableUnreachable =>
      'L’horaire n’est pas accessible. Vérifiez votre connexion et rechargez la page.';

  @override
  String get downloadSwissTimetable =>
      'Téléchargez l’horaire suisse (env. 30 Mo) dans les réglages.';

  @override
  String get locationOff => 'Les services de localisation sont désactivés.';

  @override
  String get locationDenied =>
      'Takto n’a pas accès à votre position. Autorisez-le dans les réglages du système.';

  @override
  String get list => 'Liste';

  @override
  String get map => 'Carte';

  @override
  String get locateMe => 'Me localiser';

  @override
  String get tryAgain => 'Réessayer';

  @override
  String noStopsWithin(String distance) {
    return 'Aucun arrêt dans un rayon de $distance.';
  }

  @override
  String get noStopsHint =>
      'Téléchargez l’horaire ou saisissez une clé API dans les réglages.';

  @override
  String widerRadius(String near, String far) {
    return 'Rien dans un rayon de $near ; arrêts dans un rayon de $far.';
  }

  @override
  String get osmCredit => '© Contributeurs OpenStreetMap';

  @override
  String get showClockTimes => 'Afficher l’heure';

  @override
  String get showMinutes => 'Afficher les minutes';

  @override
  String get removeFavorite => 'Retirer des favoris';

  @override
  String get addFavorite => 'Ajouter aux favoris';

  @override
  String noDeparturesHours(int hours) {
    return 'Aucun départ dans les $hours prochaines heures';
  }

  @override
  String showNextHours(int hours) {
    return 'Afficher les $hours prochaines heures';
  }

  @override
  String departuresFrom(String name) {
    return 'Départs de $name';
  }

  @override
  String get now => 'départ';

  @override
  String platform(String quay) {
    return 'Voie $quay';
  }

  @override
  String bay(String quay) {
    return 'Quai $quay';
  }

  @override
  String get cancelled => 'Supprimé';

  @override
  String get onBoard => 'À bord';

  @override
  String get firstClass => '1re classe';

  @override
  String get secondClass => '2e classe';

  @override
  String get occupancyLow => 'Faible affluence attendue';

  @override
  String get occupancyMedium => 'Affluence moyenne attendue';

  @override
  String get occupancyHigh => 'Forte affluence attendue';

  @override
  String get live => 'Temps réel';

  @override
  String get offlineNoRealtime =>
      'Horaire hors ligne, sans données en temps réel';

  @override
  String get noData => 'Aucune donnée.';

  @override
  String get downloadOfflineInSettings =>
      'Téléchargez l’horaire hors ligne dans les réglages.';

  @override
  String get tripUnavailable =>
      'Les arrêts de ce trajet ne sont pas disponibles.';

  @override
  String get sectionOffline => 'Horaire hors ligne';

  @override
  String get sectionRealtime => 'Données en temps réel';

  @override
  String get onlyInApp => 'Uniquement dans l’app';

  @override
  String get webRealtimeHint =>
      'La version web affiche l’horaire. Les retards et perturbations nécessitent l’app.';

  @override
  String get apiKeySetting => 'Clé API opentransportdata.swiss';

  @override
  String get keyNotSet => 'Non définie : seul l’horaire hors ligne est utilisé';

  @override
  String yourKey(String suffix) {
    return 'Votre clé •••$suffix';
  }

  @override
  String get builtInKey => 'Clé intégrée';

  @override
  String get liveViaServer =>
      'Pas nécessaire : les données en temps réel viennent du serveur Takto';

  @override
  String get liveFromServer =>
      'Les données en temps réel viennent du serveur Takto';

  @override
  String get sectionDisplay => 'Affichage';

  @override
  String get showMinutesSetting => 'Afficher les minutes avant le départ';

  @override
  String get otherwiseClock => 'Sinon, afficher l’heure';

  @override
  String get sectionAbout => 'À propos';

  @override
  String get aboutText =>
      'Départs des transports publics suisses. Horaires et données en temps réel : opentransportdata.swiss. Cartes : © contributeurs OpenStreetMap.';

  @override
  String get apiKey => 'Clé API';

  @override
  String get apiKeyHelp =>
      'Créez une clé gratuite pour « OJP 2.0 » sur api-manager.opentransportdata.swiss et collez-la ici.';

  @override
  String get openApiManager => 'Ouvrir l’API Manager';

  @override
  String get keyLabel => 'Clé';

  @override
  String get cancel => 'Annuler';

  @override
  String get save => 'Enregistrer';

  @override
  String downloading(int percent) {
    return 'Téléchargement… $percent %';
  }

  @override
  String packRemote(String date) {
    return 'Toute la Suisse, valable jusqu’au $date. Lu sur le serveur au besoin.';
  }

  @override
  String packExpired(String date) {
    return 'Expiré le $date. Veuillez le mettre à jour.';
  }

  @override
  String packValid(String date) {
    return 'Toute la Suisse, valable jusqu’au $date';
  }

  @override
  String get packNotDownloaded =>
      'Non téléchargé : lu sur le serveur au besoin. Téléchargez-le pour utiliser Takto sans connexion.';

  @override
  String get packNotInstalled =>
      'Non installé. Sans lui, les départs nécessitent une connexion.';

  @override
  String packAsOf(String date) {
    return 'Horaire du $date';
  }

  @override
  String get packOfferTitle => 'Télécharger l\'horaire ?';

  @override
  String get packOfferBody =>
      'Avec l\'horaire de toute la Suisse sur votre téléphone, Takto affiche les départs même sans connexion. Il se met ensuite à jour tout seul en Wi-Fi. Vous pouvez aussi le faire plus tard dans les réglages.';

  @override
  String get later => 'Plus tard';

  @override
  String get download => 'Télécharger';

  @override
  String get update => 'Mettre à jour';

  @override
  String withSize(String label, int mb) {
    return '$label ($mb Mo)';
  }

  @override
  String get delete => 'Supprimer';

  @override
  String get deleteTimetableQ => 'Supprimer l’horaire hors ligne ?';

  @override
  String get deleteTimetableBody =>
      'Les départs ne s’afficheront alors qu’avec une connexion.';

  @override
  String get checkForUpdate => 'Rechercher une mise à jour';

  @override
  String get errApiKeyRejected =>
      'Clé API refusée, vérifiez-la dans les réglages';

  @override
  String get errWebTimetableOnly => 'Version web : horaire uniquement';

  @override
  String get errNoApiKey => 'Pas de clé API : affichage de l’horaire';

  @override
  String get errNoConnectionNoPack =>
      'Pas de connexion, et l’horaire n’est pas téléchargé';

  @override
  String get errTimeout => 'Le serveur n’a pas répondu à temps';

  @override
  String errNoConnection(String detail) {
    return 'Pas de connexion ($detail)';
  }

  @override
  String get errTooManyRequests =>
      'Trop de requêtes, réessayez dans une minute';

  @override
  String errServer(int code) {
    return 'Erreur du serveur $code';
  }

  @override
  String errUnreadable(String detail) {
    return 'Réponse illisible : $detail';
  }

  @override
  String errPackUnreadable(String detail) {
    return 'L’horaire installé est illisible : $detail';
  }

  @override
  String errUpdateCheck(String reason) {
    return 'Impossible de rechercher des mises à jour ($reason).';
  }

  @override
  String get noConnection => 'pas de connexion';

  @override
  String get errChecksum =>
      'somme de contrôle incorrecte, téléchargement corrompu';

  @override
  String errDownload(String detail) {
    return 'Échec du téléchargement : $detail';
  }

  @override
  String afterArrival(String time) {
    return 'Après votre arrivée à $time';
  }

  @override
  String get fromNow => 'Dès maintenant';

  @override
  String get glassSetting => 'Verre';

  @override
  String get glassClear => 'Clair';

  @override
  String get glassTinted => 'Teinté';

  @override
  String get glassFrosted => 'Dépoli';

  @override
  String get glassHint => 'Transparence de la barre d’onglets et des boutons';

  @override
  String get pickTime => 'Date et heure';

  @override
  String get timeNow => 'Maintenant';

  @override
  String departuresAt(String when) {
    return 'Départs dès $when';
  }

  @override
  String moreLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'et $count autres lignes',
      one: 'et 1 autre ligne',
    );
    return '$_temp0';
  }

  @override
  String get featureRestaurant => 'Restaurant';

  @override
  String get featureBistro => 'Bistro';

  @override
  String get featureCatering => 'Zone catering / Distributeur';

  @override
  String get featureFamilyCoach => 'Voiture-familles avec aire de jeux';

  @override
  String get featureFamilyZone => 'Espace familles sans aire de jeux';

  @override
  String get featureQuietZone => 'Espace silence en 1re classe';

  @override
  String get featureBusinessZone => 'Espace affaires en 1re classe';

  @override
  String get featureLowFloor => 'Accès à plancher surbaissé';

  @override
  String get featureStep => 'Accès avec marche';

  @override
  String get featureSeatReservation => 'Réservation de place possible';

  @override
  String get featureSecondClassOnly => 'Seulement 2e classe';

  @override
  String get featureWifi => 'WiFi Hotspot disponible';

  @override
  String get featureFreeSurf =>
      'Connexion Internet gratuite avec l\'app FreeSurf CFF';

  @override
  String get featureBikeReservation => 'VELOS: Réservation obligatoire';

  @override
  String get featureBikeLimited => 'VELOS: Nombre de places limité';

  @override
  String get featureNoBike => 'VELOS: Pas de transport possible';

  @override
  String get formationTitle => 'Composition du train';

  @override
  String formationPending(String time) {
    return 'Composition du train dès $time';
  }

  @override
  String get directionOfTravel => 'Sens de la marche';

  @override
  String coachNumber(String number) {
    return 'Voiture $number';
  }

  @override
  String coachesTo(String range, String destination) {
    return 'Voitures $range pour $destination';
  }

  @override
  String get coachClosed => 'fermée';

  @override
  String get coachRestaurant => 'voiture-restaurant';

  @override
  String get coachFamily => 'voiture famille';

  @override
  String get coachSleeper => 'voiture-lits';

  @override
  String get coachCouchette => 'voiture-couchettes';

  @override
  String get coachNoSeats => 'sans places assises';

  @override
  String get coachLocomotive => 'locomotive';

  @override
  String get offerWheelchair => 'places pour fauteuils roulants';

  @override
  String get offerStroller => 'place pour poussettes';

  @override
  String get offerFamily => 'zone famille';

  @override
  String get offerBusiness => 'zone business';

  @override
  String get offerBicycle => 'vélos';

  @override
  String get offerBicycleReservation => 'vélos, réservation obligatoire';

  @override
  String get offerLowFloor => 'accès à plancher surbaissé';

  @override
  String get allCoaches => 'Toutes les voitures';

  @override
  String get departures => 'Départ';

  @override
  String get arrivals => 'Arrivée';

  @override
  String arrivalFrom(String origin) {
    return 'depuis $origin';
  }

  @override
  String get nowArriving => 'arrivée';

  @override
  String arrivalsAt(String when) {
    return 'Arrivées dès $when';
  }

  @override
  String noArrivalsHours(int hours) {
    return 'Aucune arrivée dans les $hours prochaines heures';
  }

  @override
  String get arrivalsNeedLive =>
      'Les arrivées nécessitent ici les données en temps réel.';

  @override
  String continuesAs(String line, String destination) {
    return 'Continue comme $line vers $destination';
  }

  @override
  String get timetableAsPdf => 'Horaire en PDF';

  @override
  String get chooseDirection => 'Choisir la direction';

  @override
  String towards(String destination) {
    return 'Direction $destination';
  }

  @override
  String towardsVia(String destination, String stop) {
    return 'Direction $destination via $stop';
  }

  @override
  String get noTimetableForLine => 'Aucun horaire trouvé pour cette ligne.';

  @override
  String timetablePeriod(String from, String to) {
    return 'Horaire $from – $to';
  }

  @override
  String get mondayToFriday => 'Lundi–vendredi';

  @override
  String get saturday => 'Samedi';

  @override
  String get sundayAndHolidays => 'Dimanches et fêtes';

  @override
  String onlyDays(String days) {
    return 'seulement $days';
  }

  @override
  String onlyTo(String destination) {
    return 'vers $destination';
  }

  @override
  String daysLikeSunday(String dates) {
    return 'Circulent aussi comme le dimanche : $dates';
  }

  @override
  String daysLikeSaturday(String dates) {
    return 'Circulent aussi comme le samedi : $dates';
  }

  @override
  String daysSpecial(String dates) {
    return 'Horaire différent les : $dates';
  }

  @override
  String pdfFooter(String date) {
    return 'Horaires prévus, sans garantie. Données : opentransportdata.swiss. Créé avec Takto le $date.';
  }

  @override
  String stopsSelected(int shown, int all) {
    return '$shown arrêts sur $all représentés ; en pointillé : arrêts omis.';
  }

  @override
  String daysWithout(String dates) {
    return 'Pas de service les : $dates';
  }

  @override
  String otherTimetableFrom(String date) {
    return 'Un autre horaire est valable dès le $date.';
  }

  @override
  String get sharePdf => 'Partager';

  @override
  String get printPdf => 'Imprimer';

  @override
  String get downloadPdf => 'Télécharger';

  @override
  String get openPdf => 'Ouvrir dans le lecteur PDF';

  @override
  String get chooseStop => 'Choisissez un arrêt à gauche.';

  @override
  String get noPdfPreview =>
      'Aperçu indisponible ici. Vous pouvez tout de même exporter le PDF en haut à droite.';

  @override
  String viaStops(String stops) {
    return 'via $stops';
  }

  @override
  String withoutStops(String stops) {
    return 'sans arrêt : $stops';
  }
}
