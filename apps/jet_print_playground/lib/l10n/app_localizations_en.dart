// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get tabEmpty => 'Empty';

  @override
  String get tabInvoice => 'Invoice';

  @override
  String get tabVatInvoice => 'VAT invoice';

  @override
  String get tabFormInvoice => 'Pre-printed form';

  @override
  String get tabLabel => 'Label';

  @override
  String get tabBarcode => 'Barcode';

  @override
  String get tabList => 'List';

  @override
  String get tabLedger => 'Ledger';

  @override
  String get tabAccountLedger => 'Account ledger';

  @override
  String get tabPackingSlip => 'Packing slip';

  @override
  String get tabPayroll => 'Payroll';

  @override
  String get tabMenu => 'Menu';

  @override
  String get tabKitchenTicket => 'Kitchen ticket';

  @override
  String get comingSoon => 'Coming soon';
}
