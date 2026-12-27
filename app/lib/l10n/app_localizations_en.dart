// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get tabFavorites => 'Favorites';

  @override
  String get tabNearby => 'Nearby';

  @override
  String get tabSearch => 'Search';

  @override
  String get tabSettings => 'Settings';

  @override
  String get searchHint => 'Search a stop';

  @override
  String get clear => 'Clear';

  @override
  String get searchIntro => 'Type the name of a stop, station or place.';

  @override
  String get recent => 'Recent';

  @override
  String get noStopsFound => 'No stops found.';

  @override
  String get done => 'Done';

  @override
  String get reorder => 'Reorder';

  @override
  String get noFavorites =>
      'No favorite stops yet.\nOpen a stop and tap the star to add it here.';

  @override
  String get noTimetable => 'No timetable';

  @override
  String get useOffline => 'Use Takto without a connection';

  @override
  String get webTimetableUnreachable =>
      'The timetable could not be reached. Check your connection and reload the page.';

  @override
  String get downloadSwissTimetable =>
      'Download the Swiss timetable (about 30 MB) in Settings.';

  @override
  String get locationOff => 'Location services are turned off.';

  @override
  String get locationDenied =>
      'Takto may not use your location. Allow it in the system settings.';

  @override
  String get list => 'List';

  @override
  String get map => 'Map';

  @override
  String get locateMe => 'Locate me';

  @override
  String get tryAgain => 'Try again';

  @override
  String noStopsWithin(String distance) {
    return 'No stops within $distance.';
  }

  @override
  String get noStopsHint =>
      'Download the timetable or set an API key in Settings.';

  @override
  String widerRadius(String near, String far) {
    return 'Nothing within $near; showing stops within $far.';
  }

  @override
  String get osmCredit => '© OpenStreetMap contributors';

  @override
  String get showClockTimes => 'Show clock times';

  @override
  String get showMinutes => 'Show minutes';

  @override
  String get removeFavorite => 'Remove from favorites';

  @override
  String get addFavorite => 'Add to favorites';

  @override
  String noDeparturesHours(int hours) {
    return 'No departures in the next $hours hours';
  }

  @override
  String showNextHours(int hours) {
    return 'Show the next $hours hours';
  }

  @override
  String departuresFrom(String name) {
    return 'Departures from $name';
  }

  @override
  String get now => 'now';

  @override
  String platform(String quay) {
    return 'Pl. $quay';
  }

  @override
  String bay(String quay) {
    return 'Bay $quay';
  }

  @override
  String get cancelled => 'Cancelled';

  @override
  String get onBoard => 'On board';

  @override
  String get firstClass => '1st class';

  @override
  String get secondClass => '2nd class';

  @override
  String get occupancyLow => 'Low occupancy expected';

  @override
  String get occupancyMedium => 'Medium occupancy expected';

  @override
  String get occupancyHigh => 'High occupancy expected';

  @override
  String get live => 'Live';

  @override
  String get offlineNoRealtime => 'Offline timetable, no real-time data';

  @override
  String get noData => 'No data.';

  @override
  String get downloadOfflineInSettings =>
      'Download the offline timetable in Settings.';

  @override
  String get tripUnavailable => 'The stops of this journey are not available.';

  @override
  String get sectionOffline => 'Offline timetable';

  @override
  String get sectionRealtime => 'Real-time data';

  @override
  String get onlyInApp => 'Only in the app';

  @override
  String get webRealtimeHint =>
      'The web version shows the timetable. Delays and disruptions need the app.';

  @override
  String get apiKeySetting => 'opentransportdata.swiss API key';

  @override
  String get keyNotSet => 'Not set: only the offline timetable is used';

  @override
  String yourKey(String suffix) {
    return 'Your key •••$suffix';
  }

  @override
  String get builtInKey => 'Built-in key';

  @override
  String get liveViaServer =>
      'Not needed: live data comes from Takto\'s server';

  @override
  String get liveFromServer => 'Live data comes from Takto\'s server';

  @override
  String get sectionDisplay => 'Display';

  @override
  String get showMinutesSetting => 'Show minutes until departure';

  @override
  String get otherwiseClock => 'Otherwise show clock times';

  @override
  String get sectionAbout => 'About';

  @override
  String get aboutText =>
      'Departures for Swiss public transport. Timetable and real-time data: opentransportdata.swiss. Maps: © OpenStreetMap contributors.';

  @override
  String get apiKey => 'API key';

  @override
  String get apiKeyHelp =>
      'Create a free key for “OJP 2.0” at api-manager.opentransportdata.swiss and paste it here.';

  @override
  String get openApiManager => 'Open the API manager';

  @override
  String get keyLabel => 'Key';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String downloading(int percent) {
    return 'Downloading… $percent %';
  }

  @override
  String packRemote(String date) {
    return 'All of Switzerland, valid until $date. Read from the server as needed.';
  }

  @override
  String packExpired(String date) {
    return 'Expired on $date. Please update.';
  }

  @override
  String packValid(String date) {
    return 'All of Switzerland, valid until $date';
  }

  @override
  String get packNotDownloaded =>
      'Not downloaded: read from the server as needed. Download it to use Takto without a connection.';

  @override
  String get packNotInstalled =>
      'Not installed. Without it, departures need a connection.';

  @override
  String packAsOf(String date) {
    return 'Timetable of $date';
  }

  @override
  String get packOfferTitle => 'Download the timetable?';

  @override
  String get packOfferBody =>
      'With the timetable for all of Switzerland on your phone, Takto shows departures without a connection too. Afterwards it keeps itself up to date on Wi-Fi. You can also do this later in Settings.';

  @override
  String get later => 'Later';

  @override
  String get download => 'Download';

  @override
  String get update => 'Update';

  @override
  String withSize(String label, int mb) {
    return '$label ($mb MB)';
  }

  @override
  String get delete => 'Delete';

  @override
  String get deleteTimetableQ => 'Delete the offline timetable?';

  @override
  String get deleteTimetableBody =>
      'Departures will then only be shown with a connection.';

  @override
  String get checkForUpdate => 'Check for update';

  @override
  String get errApiKeyRejected => 'API key rejected, check it in Settings';

  @override
  String get errWebTimetableOnly => 'Web version: timetable only';

  @override
  String get errNoApiKey => 'No API key set: showing the timetable';

  @override
  String get errNoConnectionNoPack =>
      'No connection, and the timetable is not downloaded';

  @override
  String get errTimeout => 'The server did not answer in time';

  @override
  String errNoConnection(String detail) {
    return 'No connection ($detail)';
  }

  @override
  String get errTooManyRequests => 'Too many requests, try again in a minute';

  @override
  String errServer(int code) {
    return 'Server error $code';
  }

  @override
  String errUnreadable(String detail) {
    return 'Unreadable answer: $detail';
  }

  @override
  String errPackUnreadable(String detail) {
    return 'Installed timetable is unreadable: $detail';
  }

  @override
  String errUpdateCheck(String reason) {
    return 'Could not check for updates ($reason).';
  }

  @override
  String get noConnection => 'no connection';

  @override
  String get errChecksum => 'checksum mismatch, download corrupted';

  @override
  String errDownload(String detail) {
    return 'Download failed: $detail';
  }

  @override
  String afterArrival(String time) {
    return 'After your arrival at $time';
  }

  @override
  String get fromNow => 'From now';

  @override
  String get glassSetting => 'Glass';

  @override
  String get glassClear => 'Clear';

  @override
  String get glassTinted => 'Tinted';

  @override
  String get glassFrosted => 'Frosted';

  @override
  String get glassHint => 'How see-through the tab bar and buttons are';

  @override
  String get pickTime => 'Date and time';

  @override
  String get timeNow => 'Now';

  @override
  String departuresAt(String when) {
    return 'Departures from $when';
  }

  @override
  String moreLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'and $count more lines',
      one: 'and 1 more line',
    );
    return '$_temp0';
  }

  @override
  String get featureRestaurant => 'Restaurant';

  @override
  String get featureBistro => 'Bistro';

  @override
  String get featureCatering => 'Catering zone / Vending machine';

  @override
  String get featureFamilyCoach => 'Family Coach with play area';

  @override
  String get featureFamilyZone => 'Family zone without play area';

  @override
  String get featureQuietZone => 'Quiet zone in 1st class';

  @override
  String get featureBusinessZone => 'Business zone in 1st class';

  @override
  String get featureLowFloor => 'Low-floor access';

  @override
  String get featureStep => 'Access with step';

  @override
  String get featureSeatReservation => 'Seat reservation possible';

  @override
  String get featureSecondClassOnly => '2nd class only';

  @override
  String get featureWifi => 'WiFi Hotspot available';

  @override
  String get featureFreeSurf => 'Free Internet with the SBB FreeSurf app';

  @override
  String get featureBikeReservation => 'BICYCLES: Reservation required';

  @override
  String get featureBikeLimited => 'BICYCLES: Limited number of places';

  @override
  String get featureNoBike => 'BICYCLES: Carriage not possible';

  @override
  String get formationTitle => 'Train formation';

  @override
  String formationPending(String time) {
    return 'Train formation from $time';
  }

  @override
  String get directionOfTravel => 'Direction of travel';

  @override
  String coachNumber(String number) {
    return 'Coach $number';
  }

  @override
  String coachesTo(String range, String destination) {
    return 'Coaches $range to $destination';
  }

  @override
  String get coachClosed => 'closed';

  @override
  String get coachRestaurant => 'restaurant';

  @override
  String get coachFamily => 'family coach';

  @override
  String get coachSleeper => 'sleeper';

  @override
  String get coachCouchette => 'couchettes';

  @override
  String get coachNoSeats => 'no seats';

  @override
  String get coachLocomotive => 'locomotive';

  @override
  String get offerWheelchair => 'wheelchair spaces';

  @override
  String get offerStroller => 'space for prams';

  @override
  String get offerFamily => 'family zone';

  @override
  String get offerBusiness => 'business zone';

  @override
  String get offerBicycle => 'bicycles';

  @override
  String get offerBicycleReservation => 'bicycles, reservation required';

  @override
  String get offerLowFloor => 'low-floor access';

  @override
  String get allCoaches => 'All coaches';

  @override
  String get departures => 'Departures';

  @override
  String get arrivals => 'Arrivals';

  @override
  String arrivalFrom(String origin) {
    return 'from $origin';
  }

  @override
  String get nowArriving => 'now';

  @override
  String arrivalsAt(String when) {
    return 'Arrivals from $when';
  }

  @override
  String noArrivalsHours(int hours) {
    return 'No arrivals in the next $hours hours';
  }

  @override
  String get arrivalsNeedLive => 'Arrivals need live data here.';

  @override
  String continuesAs(String line, String destination) {
    return 'Continues as $line to $destination';
  }

  @override
  String get timetableAsPdf => 'Timetable as PDF';

  @override
  String get chooseDirection => 'Choose a direction';

  @override
  String towards(String destination) {
    return 'Towards $destination';
  }

  @override
  String towardsVia(String destination, String stop) {
    return 'Towards $destination via $stop';
  }

  @override
  String get noTimetableForLine => 'No timetable found for this line.';

  @override
  String timetablePeriod(String from, String to) {
    return 'Timetable $from – $to';
  }

  @override
  String get mondayToFriday => 'Monday–Friday';

  @override
  String get saturday => 'Saturday';

  @override
  String get sundayAndHolidays => 'Sundays and public holidays';

  @override
  String onlyDays(String days) {
    return 'only $days';
  }

  @override
  String onlyTo(String destination) {
    return 'to $destination';
  }

  @override
  String daysLikeSunday(String dates) {
    return 'Also run as on Sundays: $dates';
  }

  @override
  String daysLikeSaturday(String dates) {
    return 'Also run as on Saturdays: $dates';
  }

  @override
  String daysSpecial(String dates) {
    return 'Different timetable on: $dates';
  }

  @override
  String pdfFooter(String date) {
    return 'Planned times without guarantee. Data: opentransportdata.swiss. Created with Takto on $date.';
  }

  @override
  String stopsSelected(int shown, int all) {
    return '$shown of $all stops shown; dashed: stops left out.';
  }

  @override
  String daysWithout(String dates) {
    return 'No service on: $dates';
  }

  @override
  String otherTimetableFrom(String date) {
    return 'A different timetable applies from $date.';
  }

  @override
  String get sharePdf => 'Share';

  @override
  String get printPdf => 'Print';

  @override
  String get downloadPdf => 'Download';

  @override
  String get openPdf => 'Open in PDF viewer';

  @override
  String get chooseStop => 'Choose a stop on the left.';

  @override
  String get noPdfPreview =>
      'No preview available here. You can still export the PDF at the top right.';

  @override
  String viaStops(String stops) {
    return 'via $stops';
  }

  @override
  String withoutStops(String stops) {
    return 'does not stop at $stops';
  }
}
