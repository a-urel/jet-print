// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get tabEmpty => 'Leer';

  @override
  String get tabInvoice => 'Rechnung';

  @override
  String get tabVatInvoice => 'Rechnung nach MwSt.';

  @override
  String get tabFormInvoice => 'Vordruck';

  @override
  String get tabLabel => 'Etikett';

  @override
  String get tabBarcode => 'Barcode';

  @override
  String get tabList => 'Liste';

  @override
  String get tabLedger => 'Journal';

  @override
  String get tabAccountLedger => 'Kontenblätter';

  @override
  String get tabPackingSlip => 'Lieferschein';

  @override
  String get tabPayroll => 'Gehaltsabrechnung';

  @override
  String get tabMenu => 'Speisekarte';

  @override
  String get tabKitchenTicket => 'Küchenbon';

  @override
  String get comingSoon => 'Demnächst';
}
