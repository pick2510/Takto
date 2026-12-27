import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_it.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('fr'),
    Locale('it'),
  ];

  /// No description provided for @tabFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get tabFavorites;

  /// No description provided for @tabNearby.
  ///
  /// In en, this message translates to:
  /// **'Nearby'**
  String get tabNearby;

  /// No description provided for @tabSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get tabSearch;

  /// No description provided for @tabSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tabSettings;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search a stop'**
  String get searchHint;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @searchIntro.
  ///
  /// In en, this message translates to:
  /// **'Type the name of a stop, station or place.'**
  String get searchIntro;

  /// No description provided for @recent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recent;

  /// No description provided for @noStopsFound.
  ///
  /// In en, this message translates to:
  /// **'No stops found.'**
  String get noStopsFound;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @reorder.
  ///
  /// In en, this message translates to:
  /// **'Reorder'**
  String get reorder;

  /// No description provided for @noFavorites.
  ///
  /// In en, this message translates to:
  /// **'No favorite stops yet.\nOpen a stop and tap the star to add it here.'**
  String get noFavorites;

  /// No description provided for @noTimetable.
  ///
  /// In en, this message translates to:
  /// **'No timetable'**
  String get noTimetable;

  /// No description provided for @useOffline.
  ///
  /// In en, this message translates to:
  /// **'Use Takto without a connection'**
  String get useOffline;

  /// No description provided for @webTimetableUnreachable.
  ///
  /// In en, this message translates to:
  /// **'The timetable could not be reached. Check your connection and reload the page.'**
  String get webTimetableUnreachable;

  /// No description provided for @downloadSwissTimetable.
  ///
  /// In en, this message translates to:
  /// **'Download the Swiss timetable (about 30 MB) in Settings.'**
  String get downloadSwissTimetable;

  /// No description provided for @locationOff.
  ///
  /// In en, this message translates to:
  /// **'Location services are turned off.'**
  String get locationOff;

  /// No description provided for @locationDenied.
  ///
  /// In en, this message translates to:
  /// **'Takto may not use your location. Allow it in the system settings.'**
  String get locationDenied;

  /// No description provided for @list.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get list;

  /// No description provided for @map.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get map;

  /// No description provided for @locateMe.
  ///
  /// In en, this message translates to:
  /// **'Locate me'**
  String get locateMe;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @noStopsWithin.
  ///
  /// In en, this message translates to:
  /// **'No stops within {distance}.'**
  String noStopsWithin(String distance);

  /// No description provided for @noStopsHint.
  ///
  /// In en, this message translates to:
  /// **'Download the timetable or set an API key in Settings.'**
  String get noStopsHint;

  /// No description provided for @widerRadius.
  ///
  /// In en, this message translates to:
  /// **'Nothing within {near}; showing stops within {far}.'**
  String widerRadius(String near, String far);

  /// No description provided for @osmCredit.
  ///
  /// In en, this message translates to:
  /// **'© OpenStreetMap contributors'**
  String get osmCredit;

  /// No description provided for @showClockTimes.
  ///
  /// In en, this message translates to:
  /// **'Show clock times'**
  String get showClockTimes;

  /// No description provided for @showMinutes.
  ///
  /// In en, this message translates to:
  /// **'Show minutes'**
  String get showMinutes;

  /// No description provided for @removeFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get removeFavorite;

  /// No description provided for @addFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get addFavorite;

  /// No description provided for @noDeparturesHours.
  ///
  /// In en, this message translates to:
  /// **'No departures in the next {hours} hours'**
  String noDeparturesHours(int hours);

  /// No description provided for @showNextHours.
  ///
  /// In en, this message translates to:
  /// **'Show the next {hours} hours'**
  String showNextHours(int hours);

  /// No description provided for @departuresFrom.
  ///
  /// In en, this message translates to:
  /// **'Departures from {name}'**
  String departuresFrom(String name);

  /// No description provided for @now.
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get now;

  /// No description provided for @platform.
  ///
  /// In en, this message translates to:
  /// **'Pl. {quay}'**
  String platform(String quay);

  /// No description provided for @bay.
  ///
  /// In en, this message translates to:
  /// **'Bay {quay}'**
  String bay(String quay);

  /// No description provided for @cancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get cancelled;

  /// Journey view: card with occupancy and the vehicle's features (restaurant, family zone, bikes)
  ///
  /// In en, this message translates to:
  /// **'On board'**
  String get onBoard;

  /// No description provided for @firstClass.
  ///
  /// In en, this message translates to:
  /// **'1st class'**
  String get firstClass;

  /// No description provided for @secondClass.
  ///
  /// In en, this message translates to:
  /// **'2nd class'**
  String get secondClass;

  /// No description provided for @occupancyLow.
  ///
  /// In en, this message translates to:
  /// **'Low occupancy expected'**
  String get occupancyLow;

  /// No description provided for @occupancyMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium occupancy expected'**
  String get occupancyMedium;

  /// No description provided for @occupancyHigh.
  ///
  /// In en, this message translates to:
  /// **'High occupancy expected'**
  String get occupancyHigh;

  /// No description provided for @live.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get live;

  /// No description provided for @offlineNoRealtime.
  ///
  /// In en, this message translates to:
  /// **'Offline timetable, no real-time data'**
  String get offlineNoRealtime;

  /// No description provided for @noData.
  ///
  /// In en, this message translates to:
  /// **'No data.'**
  String get noData;

  /// No description provided for @downloadOfflineInSettings.
  ///
  /// In en, this message translates to:
  /// **'Download the offline timetable in Settings.'**
  String get downloadOfflineInSettings;

  /// No description provided for @tripUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The stops of this journey are not available.'**
  String get tripUnavailable;

  /// No description provided for @sectionOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline timetable'**
  String get sectionOffline;

  /// No description provided for @sectionRealtime.
  ///
  /// In en, this message translates to:
  /// **'Real-time data'**
  String get sectionRealtime;

  /// No description provided for @onlyInApp.
  ///
  /// In en, this message translates to:
  /// **'Only in the app'**
  String get onlyInApp;

  /// No description provided for @webRealtimeHint.
  ///
  /// In en, this message translates to:
  /// **'The web version shows the timetable. Delays and disruptions need the app.'**
  String get webRealtimeHint;

  /// No description provided for @apiKeySetting.
  ///
  /// In en, this message translates to:
  /// **'opentransportdata.swiss API key'**
  String get apiKeySetting;

  /// No description provided for @keyNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set: only the offline timetable is used'**
  String get keyNotSet;

  /// No description provided for @yourKey.
  ///
  /// In en, this message translates to:
  /// **'Your key •••{suffix}'**
  String yourKey(String suffix);

  /// No description provided for @builtInKey.
  ///
  /// In en, this message translates to:
  /// **'Built-in key'**
  String get builtInKey;

  /// No description provided for @liveViaServer.
  ///
  /// In en, this message translates to:
  /// **'Not needed: live data comes from Takto\'s server'**
  String get liveViaServer;

  /// Web version, settings: where its live data come from
  ///
  /// In en, this message translates to:
  /// **'Live data comes from Takto\'s server'**
  String get liveFromServer;

  /// No description provided for @sectionDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get sectionDisplay;

  /// No description provided for @showMinutesSetting.
  ///
  /// In en, this message translates to:
  /// **'Show minutes until departure'**
  String get showMinutesSetting;

  /// No description provided for @otherwiseClock.
  ///
  /// In en, this message translates to:
  /// **'Otherwise show clock times'**
  String get otherwiseClock;

  /// No description provided for @sectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get sectionAbout;

  /// No description provided for @aboutText.
  ///
  /// In en, this message translates to:
  /// **'Departures for Swiss public transport. Timetable and real-time data: opentransportdata.swiss. Maps: © OpenStreetMap contributors.'**
  String get aboutText;

  /// No description provided for @apiKey.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get apiKey;

  /// No description provided for @apiKeyHelp.
  ///
  /// In en, this message translates to:
  /// **'Create a free key for “OJP 2.0” at api-manager.opentransportdata.swiss and paste it here.'**
  String get apiKeyHelp;

  /// No description provided for @openApiManager.
  ///
  /// In en, this message translates to:
  /// **'Open the API manager'**
  String get openApiManager;

  /// No description provided for @keyLabel.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get keyLabel;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @downloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading… {percent} %'**
  String downloading(int percent);

  /// No description provided for @packRemote.
  ///
  /// In en, this message translates to:
  /// **'All of Switzerland, valid until {date}. Read from the server as needed.'**
  String packRemote(String date);

  /// No description provided for @packExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired on {date}. Please update.'**
  String packExpired(String date);

  /// No description provided for @packValid.
  ///
  /// In en, this message translates to:
  /// **'All of Switzerland, valid until {date}'**
  String packValid(String date);

  /// No description provided for @packNotDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Not downloaded: read from the server as needed. Download it to use Takto without a connection.'**
  String get packNotDownloaded;

  /// No description provided for @packNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'Not installed. Without it, departures need a connection.'**
  String get packNotInstalled;

  /// No description provided for @packAsOf.
  ///
  /// In en, this message translates to:
  /// **'Timetable of {date}'**
  String packAsOf(String date);

  /// No description provided for @packOfferTitle.
  ///
  /// In en, this message translates to:
  /// **'Download the timetable?'**
  String get packOfferTitle;

  /// No description provided for @packOfferBody.
  ///
  /// In en, this message translates to:
  /// **'With the timetable for all of Switzerland on your phone, Takto shows departures without a connection too. Afterwards it keeps itself up to date on Wi-Fi. You can also do this later in Settings.'**
  String get packOfferBody;

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @update.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get update;

  /// No description provided for @withSize.
  ///
  /// In en, this message translates to:
  /// **'{label} ({mb} MB)'**
  String withSize(String label, int mb);

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deleteTimetableQ.
  ///
  /// In en, this message translates to:
  /// **'Delete the offline timetable?'**
  String get deleteTimetableQ;

  /// No description provided for @deleteTimetableBody.
  ///
  /// In en, this message translates to:
  /// **'Departures will then only be shown with a connection.'**
  String get deleteTimetableBody;

  /// No description provided for @checkForUpdate.
  ///
  /// In en, this message translates to:
  /// **'Check for update'**
  String get checkForUpdate;

  /// No description provided for @errApiKeyRejected.
  ///
  /// In en, this message translates to:
  /// **'API key rejected, check it in Settings'**
  String get errApiKeyRejected;

  /// No description provided for @errWebTimetableOnly.
  ///
  /// In en, this message translates to:
  /// **'Web version: timetable only'**
  String get errWebTimetableOnly;

  /// No description provided for @errNoApiKey.
  ///
  /// In en, this message translates to:
  /// **'No API key set: showing the timetable'**
  String get errNoApiKey;

  /// No description provided for @errNoConnectionNoPack.
  ///
  /// In en, this message translates to:
  /// **'No connection, and the timetable is not downloaded'**
  String get errNoConnectionNoPack;

  /// No description provided for @errTimeout.
  ///
  /// In en, this message translates to:
  /// **'The server did not answer in time'**
  String get errTimeout;

  /// No description provided for @errNoConnection.
  ///
  /// In en, this message translates to:
  /// **'No connection ({detail})'**
  String errNoConnection(String detail);

  /// No description provided for @errTooManyRequests.
  ///
  /// In en, this message translates to:
  /// **'Too many requests, try again in a minute'**
  String get errTooManyRequests;

  /// No description provided for @errServer.
  ///
  /// In en, this message translates to:
  /// **'Server error {code}'**
  String errServer(int code);

  /// No description provided for @errUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Unreadable answer: {detail}'**
  String errUnreadable(String detail);

  /// No description provided for @errPackUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Installed timetable is unreadable: {detail}'**
  String errPackUnreadable(String detail);

  /// No description provided for @errUpdateCheck.
  ///
  /// In en, this message translates to:
  /// **'Could not check for updates ({reason}).'**
  String errUpdateCheck(String reason);

  /// No description provided for @noConnection.
  ///
  /// In en, this message translates to:
  /// **'no connection'**
  String get noConnection;

  /// No description provided for @errChecksum.
  ///
  /// In en, this message translates to:
  /// **'checksum mismatch, download corrupted'**
  String get errChecksum;

  /// No description provided for @errDownload.
  ///
  /// In en, this message translates to:
  /// **'Download failed: {detail}'**
  String errDownload(String detail);

  /// No description provided for @afterArrival.
  ///
  /// In en, this message translates to:
  /// **'After your arrival at {time}'**
  String afterArrival(String time);

  /// No description provided for @fromNow.
  ///
  /// In en, this message translates to:
  /// **'From now'**
  String get fromNow;

  /// No description provided for @glassSetting.
  ///
  /// In en, this message translates to:
  /// **'Glass'**
  String get glassSetting;

  /// No description provided for @glassClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get glassClear;

  /// No description provided for @glassTinted.
  ///
  /// In en, this message translates to:
  /// **'Tinted'**
  String get glassTinted;

  /// No description provided for @glassFrosted.
  ///
  /// In en, this message translates to:
  /// **'Frosted'**
  String get glassFrosted;

  /// No description provided for @glassHint.
  ///
  /// In en, this message translates to:
  /// **'How see-through the tab bar and buttons are'**
  String get glassHint;

  /// No description provided for @pickTime.
  ///
  /// In en, this message translates to:
  /// **'Date and time'**
  String get pickTime;

  /// No description provided for @timeNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get timeNow;

  /// No description provided for @departuresAt.
  ///
  /// In en, this message translates to:
  /// **'Departures from {when}'**
  String departuresAt(String when);

  /// Screen reader text for the … after the connecting lines at a stop
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{and 1 more line} other{and {count} more lines}}'**
  String moreLines(int count);

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'Restaurant'**
  String get featureRestaurant;

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'Bistro'**
  String get featureBistro;

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'Catering zone / Vending machine'**
  String get featureCatering;

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'Family Coach with play area'**
  String get featureFamilyCoach;

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'Family zone without play area'**
  String get featureFamilyZone;

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'Quiet zone in 1st class'**
  String get featureQuietZone;

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'Business zone in 1st class'**
  String get featureBusinessZone;

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'Low-floor access'**
  String get featureLowFloor;

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'Access with step'**
  String get featureStep;

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'Seat reservation possible'**
  String get featureSeatReservation;

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'2nd class only'**
  String get featureSecondClassOnly;

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'WiFi Hotspot available'**
  String get featureWifi;

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'Free Internet with the SBB FreeSurf app'**
  String get featureFreeSurf;

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'BICYCLES: Reservation required'**
  String get featureBikeReservation;

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'BICYCLES: Limited number of places'**
  String get featureBikeLimited;

  /// On-board feature of a trip from the offline timetable (HRDF attribute text)
  ///
  /// In en, this message translates to:
  /// **'BICYCLES: Carriage not possible'**
  String get featureNoBike;

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'Train formation'**
  String get formationTitle;

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'Train formation from {time}'**
  String formationPending(String time);

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'Direction of travel'**
  String get directionOfTravel;

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'Coach {number}'**
  String coachNumber(String number);

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'Coaches {range} to {destination}'**
  String coachesTo(String range, String destination);

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'closed'**
  String get coachClosed;

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'restaurant'**
  String get coachRestaurant;

  /// No description provided for @coachFamily.
  ///
  /// In en, this message translates to:
  /// **'family coach'**
  String get coachFamily;

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'sleeper'**
  String get coachSleeper;

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'couchettes'**
  String get coachCouchette;

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'no seats'**
  String get coachNoSeats;

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'locomotive'**
  String get coachLocomotive;

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'wheelchair spaces'**
  String get offerWheelchair;

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'space for prams'**
  String get offerStroller;

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'family zone'**
  String get offerFamily;

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'business zone'**
  String get offerBusiness;

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'bicycles'**
  String get offerBicycle;

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'bicycles, reservation required'**
  String get offerBicycleReservation;

  /// Train formation (coach strip on a train's journey)
  ///
  /// In en, this message translates to:
  /// **'low-floor access'**
  String get offerLowFloor;

  /// Train formation: before what every coach offers, shown once instead of under each coach
  ///
  /// In en, this message translates to:
  /// **'All coaches'**
  String get allCoaches;

  /// No description provided for @departures.
  ///
  /// In en, this message translates to:
  /// **'Departures'**
  String get departures;

  /// No description provided for @arrivals.
  ///
  /// In en, this message translates to:
  /// **'Arrivals'**
  String get arrivals;

  /// No description provided for @arrivalFrom.
  ///
  /// In en, this message translates to:
  /// **'from {origin}'**
  String arrivalFrom(String origin);

  /// No description provided for @nowArriving.
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get nowArriving;

  /// No description provided for @arrivalsAt.
  ///
  /// In en, this message translates to:
  /// **'Arrivals from {when}'**
  String arrivalsAt(String when);

  /// No description provided for @noArrivalsHours.
  ///
  /// In en, this message translates to:
  /// **'No arrivals in the next {hours} hours'**
  String noArrivalsHours(int hours);

  /// No description provided for @arrivalsNeedLive.
  ///
  /// In en, this message translates to:
  /// **'Arrivals need live data here.'**
  String get arrivalsNeedLive;

  /// Below a journey's last stop: the vehicle goes on under another line number, passengers stay seated
  ///
  /// In en, this message translates to:
  /// **'Continues as {line} to {destination}'**
  String continuesAs(String line, String destination);

  /// No description provided for @timetableAsPdf.
  ///
  /// In en, this message translates to:
  /// **'Timetable as PDF'**
  String get timetableAsPdf;

  /// No description provided for @chooseDirection.
  ///
  /// In en, this message translates to:
  /// **'Choose a direction'**
  String get chooseDirection;

  /// No description provided for @towards.
  ///
  /// In en, this message translates to:
  /// **'Towards {destination}'**
  String towards(String destination);

  /// No description provided for @towardsVia.
  ///
  /// In en, this message translates to:
  /// **'Towards {destination} via {stop}'**
  String towardsVia(String destination, String stop);

  /// No description provided for @noTimetableForLine.
  ///
  /// In en, this message translates to:
  /// **'No timetable found for this line.'**
  String get noTimetableForLine;

  /// No description provided for @timetablePeriod.
  ///
  /// In en, this message translates to:
  /// **'Timetable {from} – {to}'**
  String timetablePeriod(String from, String to);

  /// No description provided for @mondayToFriday.
  ///
  /// In en, this message translates to:
  /// **'Monday–Friday'**
  String get mondayToFriday;

  /// No description provided for @saturday.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get saturday;

  /// No description provided for @sundayAndHolidays.
  ///
  /// In en, this message translates to:
  /// **'Sundays and public holidays'**
  String get sundayAndHolidays;

  /// No description provided for @onlyDays.
  ///
  /// In en, this message translates to:
  /// **'only {days}'**
  String onlyDays(String days);

  /// No description provided for @onlyTo.
  ///
  /// In en, this message translates to:
  /// **'to {destination}'**
  String onlyTo(String destination);

  /// No description provided for @daysLikeSunday.
  ///
  /// In en, this message translates to:
  /// **'Also run as on Sundays: {dates}'**
  String daysLikeSunday(String dates);

  /// No description provided for @daysLikeSaturday.
  ///
  /// In en, this message translates to:
  /// **'Also run as on Saturdays: {dates}'**
  String daysLikeSaturday(String dates);

  /// No description provided for @daysSpecial.
  ///
  /// In en, this message translates to:
  /// **'Different timetable on: {dates}'**
  String daysSpecial(String dates);

  /// No description provided for @pdfFooter.
  ///
  /// In en, this message translates to:
  /// **'Planned times without guarantee. Data: opentransportdata.swiss. Created with Takto on {date}.'**
  String pdfFooter(String date);

  /// No description provided for @stopsSelected.
  ///
  /// In en, this message translates to:
  /// **'{shown} of {all} stops shown; dashed: stops left out.'**
  String stopsSelected(int shown, int all);

  /// No description provided for @daysWithout.
  ///
  /// In en, this message translates to:
  /// **'No service on: {dates}'**
  String daysWithout(String dates);

  /// No description provided for @otherTimetableFrom.
  ///
  /// In en, this message translates to:
  /// **'A different timetable applies from {date}.'**
  String otherTimetableFrom(String date);

  /// No description provided for @sharePdf.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get sharePdf;

  /// No description provided for @printPdf.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get printPdf;

  /// No description provided for @downloadPdf.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get downloadPdf;

  /// No description provided for @openPdf.
  ///
  /// In en, this message translates to:
  /// **'Open in PDF viewer'**
  String get openPdf;

  /// No description provided for @chooseStop.
  ///
  /// In en, this message translates to:
  /// **'Choose a stop on the left.'**
  String get chooseStop;

  /// No description provided for @noPdfPreview.
  ///
  /// In en, this message translates to:
  /// **'No preview available here. You can still export the PDF at the top right.'**
  String get noPdfPreview;

  /// No description provided for @viaStops.
  ///
  /// In en, this message translates to:
  /// **'via {stops}'**
  String viaStops(String stops);

  /// No description provided for @withoutStops.
  ///
  /// In en, this message translates to:
  /// **'does not stop at {stops}'**
  String withoutStops(String stops);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en', 'fr', 'it'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
    case 'it':
      return AppLocalizationsIt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
