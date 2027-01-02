// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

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
    Locale('en'),
    Locale('de'),
    Locale('tr')
  ];

  /// Tab label for the blank designer canvas (manual design testing over the invoice data).
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get tabEmpty;

  /// Tab label for the invoice designer demo (the live report).
  ///
  /// In en, this message translates to:
  /// **'Invoice'**
  String get tabInvoice;

  /// Tab label for the demo of an invoice whose lines are grouped by VAT rate.
  ///
  /// In en, this message translates to:
  /// **'VAT invoice'**
  String get tabVatInvoice;

  /// Tab label for the demo of a Turkish invoice printed onto a pre-printed form, as an original and a copy.
  ///
  /// In en, this message translates to:
  /// **'Pre-printed form'**
  String get tabFormInvoice;

  /// Tab label for the label-printing report demo (placeholder).
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get tabLabel;

  /// Tab label for the barcode product-label report demo.
  ///
  /// In en, this message translates to:
  /// **'Barcode'**
  String get tabBarcode;

  /// Tab label for the list report designer demo.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get tabList;

  /// Big-list sales-ledger demo tab label
  ///
  /// In en, this message translates to:
  /// **'Ledger'**
  String get tabLedger;

  /// Tab label for the demo of a Turkish subsidiary ledger: accounts with totals in their headers, and totals carried from page to page.
  ///
  /// In en, this message translates to:
  /// **'Account ledger'**
  String get tabAccountLedger;

  /// Tab label for the packing-slip / delivery-note designer demo.
  ///
  /// In en, this message translates to:
  /// **'Packing slip'**
  String get tabPackingSlip;

  /// Tab label for the payroll pay-stub designer demo.
  ///
  /// In en, this message translates to:
  /// **'Payroll'**
  String get tabPayroll;

  /// Tab label for the restaurant-menu picture demo.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get tabMenu;

  /// Tab label for the kitchen-ticket demo: one order on an 80 mm thermal roll, one ticket per station.
  ///
  /// In en, this message translates to:
  /// **'Kitchen ticket'**
  String get tabKitchenTicket;

  /// Placeholder note shown on a report demo tab that isn't built yet.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get comingSoon;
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
      <String>['de', 'en', 'tr'].contains(locale.languageCode);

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
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
