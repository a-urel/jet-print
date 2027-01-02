// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get tabEmpty => 'Boş';

  @override
  String get tabInvoice => 'Fatura';

  @override
  String get tabVatInvoice => 'KDV\'li fatura';

  @override
  String get tabFormInvoice => 'Matbu fatura';

  @override
  String get tabLabel => 'Etiket';

  @override
  String get tabBarcode => 'Barkod';

  @override
  String get tabList => 'Liste';

  @override
  String get tabLedger => 'Satışlar';

  @override
  String get tabAccountLedger => 'Muavin defter';

  @override
  String get tabPackingSlip => 'İrsaliye';

  @override
  String get tabPayroll => 'Bordro';

  @override
  String get tabMenu => 'Menü';

  @override
  String get tabKitchenTicket => 'Mutfak fişi';

  @override
  String get comingSoon => 'Yakında';
}
