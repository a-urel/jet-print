import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'jet_print_localizations_de.dart';
import 'jet_print_localizations_en.dart';
import 'jet_print_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of JetPrintLocalizations
/// returned by `JetPrintLocalizations.of(context)`.
///
/// Applications need to include `JetPrintLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/jet_print_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: JetPrintLocalizations.localizationsDelegates,
///   supportedLocales: JetPrintLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the JetPrintLocalizations.supportedLocales
/// property.
abstract class JetPrintLocalizations {
  JetPrintLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static JetPrintLocalizations of(BuildContext context) {
    return Localizations.of<JetPrintLocalizations>(
        context, JetPrintLocalizations)!;
  }

  static const LocalizationsDelegate<JetPrintLocalizations> delegate =
      _JetPrintLocalizationsDelegate();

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

  /// Placeholder report name shown in the designer top bar before a report is named.
  ///
  /// In en, this message translates to:
  /// **'Untitled report'**
  String get reportTitlePlaceholder;

  /// Top-bar action: open a print preview of the report. Non-functional placeholder this iteration.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get actionPreview;

  /// Tooltip for the Preview top-bar action.
  ///
  /// In en, this message translates to:
  /// **'Preview the report'**
  String get actionPreviewTooltip;

  /// Top-bar action: save the report. Non-functional placeholder this iteration.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get actionSave;

  /// Tooltip for the Save top-bar action.
  ///
  /// In en, this message translates to:
  /// **'Save the report'**
  String get actionSaveTooltip;

  /// Top-bar action: export the report. Non-functional placeholder this iteration.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get actionExport;

  /// Tooltip for the Export top-bar action.
  ///
  /// In en, this message translates to:
  /// **'Export the report'**
  String get actionExportTooltip;

  /// Top-bar action: open a saved report from a file (wired to the host's onOpenRequested).
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get actionOpen;

  /// Tooltip for the Open top-bar action.
  ///
  /// In en, this message translates to:
  /// **'Open a report'**
  String get actionOpenTooltip;

  /// Tooltip for the Undo top-bar icon button (history group).
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get actionUndoTooltip;

  /// Tooltip for the Redo top-bar icon button (history group).
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get actionRedoTooltip;

  /// Tooltip for the Zoom in top-bar icon button (zoom group).
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get actionZoomInTooltip;

  /// Tooltip for the Zoom out top-bar icon button (zoom group).
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get actionZoomOutTooltip;

  /// Tooltip for the editable zoom-level field and its dropdown caret in the top-bar zoom group.
  ///
  /// In en, this message translates to:
  /// **'Zoom level — type a percentage, or pick a preset or fit mode'**
  String get actionZoomFieldTooltip;

  /// Tooltip for the preview screen's zoom label, which fits the page to the viewport width when tapped.
  ///
  /// In en, this message translates to:
  /// **'Fit to width'**
  String get actionZoomFitTooltip;

  /// Zoom dropdown row: scale so the page width fills the viewport (sticky).
  ///
  /// In en, this message translates to:
  /// **'Fit width'**
  String get menuZoomFitWidth;

  /// Zoom dropdown row: scale so the whole page fits the viewport (sticky).
  ///
  /// In en, this message translates to:
  /// **'Fit page'**
  String get menuZoomFitPage;

  /// Tooltip for the grid view-toggle in the top bar.
  ///
  /// In en, this message translates to:
  /// **'Show grid'**
  String get toggleGridTooltip;

  /// Tooltip for the rulers view-toggle in the top bar.
  ///
  /// In en, this message translates to:
  /// **'Show rulers'**
  String get toggleRulerTooltip;

  /// Tooltip for the snap-to-grid view-toggle in the top bar.
  ///
  /// In en, this message translates to:
  /// **'Snap to grid'**
  String get toggleSnapTooltip;

  /// Label for the Cut clipboard action — toolbar tooltip and context-menu item. The keyboard-shortcut hint (e.g. ⌘X / Ctrl+X) is composed in code, not in this string.
  ///
  /// In en, this message translates to:
  /// **'Cut'**
  String get actionCutTooltip;

  /// Label for the Copy clipboard action — toolbar tooltip and context-menu item. The keyboard-shortcut hint (e.g. ⌘C / Ctrl+C) is composed in code, not in this string.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get actionCopyTooltip;

  /// Label for the Paste clipboard action — toolbar tooltip and context-menu item. The keyboard-shortcut hint (e.g. ⌘V / Ctrl+V) is composed in code, not in this string.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get actionPasteTooltip;

  /// Context-menu item: duplicate the selection in place (fresh ids, offset copy). Menu-only; the shortcut hint (⌘D / Ctrl+D) is composed in code.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get menuDuplicate;

  /// Context-menu item: delete the selection. Menu-only; the Delete-key hint has no modifier glyph.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get menuDelete;

  /// Right-panel tab caption for the data source / fields panel (default-active tab).
  ///
  /// In en, this message translates to:
  /// **'Data Source'**
  String get tabDataSource;

  /// Right-panel tab caption for the report outline / element tree panel.
  ///
  /// In en, this message translates to:
  /// **'Outline'**
  String get tabOutline;

  /// Right-panel tab caption for the properties panel.
  ///
  /// In en, this message translates to:
  /// **'Properties'**
  String get tabProperties;

  /// Data Source panel empty state shown when no data-source structure is attached to the designer.
  ///
  /// In en, this message translates to:
  /// **'No data source attached.'**
  String get dataSourceEmpty;

  /// Button in the empty Data Source panel that lets the author attach a *.jetreport.datasource file.
  ///
  /// In en, this message translates to:
  /// **'Select data source'**
  String get dataSourceSelect;

  /// Toolbox element: a static or data-bound text element. Shown as an icon-button tooltip.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get toolboxTextEntry;

  /// Toolbox element: a line or rectangle shape element.
  ///
  /// In en, this message translates to:
  /// **'Shape'**
  String get toolboxShapeEntry;

  /// Toolbox element: a tabular layout element.
  ///
  /// In en, this message translates to:
  /// **'Table'**
  String get toolboxTableEntry;

  /// Toolbox element: a picture / logo element.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get toolboxImageEntry;

  /// Toolbox element: a chart / graph element.
  ///
  /// In en, this message translates to:
  /// **'Chart'**
  String get toolboxChartEntry;

  /// Toolbox element: a barcode / QR element.
  ///
  /// In en, this message translates to:
  /// **'Barcode'**
  String get toolboxBarcodeEntry;

  /// Hint shown on the empty design surface page so it never reads as a blank void.
  ///
  /// In en, this message translates to:
  /// **'Drag elements from the toolbox onto the page to begin.'**
  String get surfaceEmptyHint;

  /// Caption on the design-surface badge for the report header band (printed once at the report start). Modelled as BandType.title.
  ///
  /// In en, this message translates to:
  /// **'Report Header'**
  String get bandTypeTitle;

  /// Caption on the design-surface badge for a Page Header band (repeated atop every page).
  ///
  /// In en, this message translates to:
  /// **'Page Header'**
  String get bandTypePageHeader;

  /// Caption on the design-surface badge for a Column Header band.
  ///
  /// In en, this message translates to:
  /// **'Column Header'**
  String get bandTypeColumnHeader;

  /// Caption on the design-surface badge for a Group Header band (printed when a group key changes).
  ///
  /// In en, this message translates to:
  /// **'Group Header'**
  String get bandTypeGroupHeader;

  /// Caption on the design-surface badge for a Detail band (repeated once per data row).
  ///
  /// In en, this message translates to:
  /// **'Detail'**
  String get bandTypeDetail;

  /// Caption on the design-surface badge for a Group Footer band (printed when a group ends).
  ///
  /// In en, this message translates to:
  /// **'Group Footer'**
  String get bandTypeGroupFooter;

  /// Caption on the design-surface badge for a Column Footer band.
  ///
  /// In en, this message translates to:
  /// **'Column Footer'**
  String get bandTypeColumnFooter;

  /// Caption on the design-surface badge for a Page Footer band (repeated at the bottom of every page).
  ///
  /// In en, this message translates to:
  /// **'Page Footer'**
  String get bandTypePageFooter;

  /// Caption on the design-surface badge for the report footer band (printed once at the report end). Modelled as BandType.summary.
  ///
  /// In en, this message translates to:
  /// **'Report Footer'**
  String get bandTypeSummary;

  /// Caption on the design-surface badge for a Background band (drawn behind every page).
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get bandTypeBackground;

  /// Caption on the design-surface badge for a No Data band (printed instead of details when the data set is empty).
  ///
  /// In en, this message translates to:
  /// **'No Data'**
  String get bandTypeNoData;

  /// Tooltip on the collapsed toolbox rail's expand button (narrow window).
  ///
  /// In en, this message translates to:
  /// **'Expand toolbox'**
  String get expandToolboxTooltip;

  /// Tooltip on the expanded toolbox overlay's collapse button (narrow window).
  ///
  /// In en, this message translates to:
  /// **'Collapse toolbox'**
  String get collapseToolboxTooltip;

  /// Tooltip on the collapsed right-panel rail's expand button (narrow window).
  ///
  /// In en, this message translates to:
  /// **'Expand panel'**
  String get expandPanelTooltip;

  /// Tooltip on the expanded right-panel overlay's collapse button (narrow window).
  ///
  /// In en, this message translates to:
  /// **'Collapse panel'**
  String get collapsePanelTooltip;

  /// Accessible name / tooltip for the top-bar Arrange menu button (align, distribute and z-order actions).
  ///
  /// In en, this message translates to:
  /// **'Arrange'**
  String get actionArrangeTooltip;

  /// Arrange menu: align the selection's left edges.
  ///
  /// In en, this message translates to:
  /// **'Align left'**
  String get arrangeAlignLeft;

  /// Arrange menu: center the selection horizontally.
  ///
  /// In en, this message translates to:
  /// **'Align center'**
  String get arrangeAlignCenter;

  /// Arrange menu: align the selection's right edges.
  ///
  /// In en, this message translates to:
  /// **'Align right'**
  String get arrangeAlignRight;

  /// Arrange menu: align the selection's top edges.
  ///
  /// In en, this message translates to:
  /// **'Align top'**
  String get arrangeAlignTop;

  /// Arrange menu: center the selection vertically.
  ///
  /// In en, this message translates to:
  /// **'Align middle'**
  String get arrangeAlignMiddle;

  /// Arrange menu: align the selection's bottom edges.
  ///
  /// In en, this message translates to:
  /// **'Align bottom'**
  String get arrangeAlignBottom;

  /// Arrange menu: space the selection evenly along the horizontal axis.
  ///
  /// In en, this message translates to:
  /// **'Distribute horizontally'**
  String get arrangeDistributeHorizontally;

  /// Arrange menu: space the selection evenly along the vertical axis.
  ///
  /// In en, this message translates to:
  /// **'Distribute vertically'**
  String get arrangeDistributeVertically;

  /// Arrange menu: move the selection to the very front of the z-order.
  ///
  /// In en, this message translates to:
  /// **'Bring to front'**
  String get arrangeBringToFront;

  /// Arrange menu: move the selection one step toward the front.
  ///
  /// In en, this message translates to:
  /// **'Bring forward'**
  String get arrangeBringForward;

  /// Arrange menu: move the selection one step toward the back.
  ///
  /// In en, this message translates to:
  /// **'Send backward'**
  String get arrangeSendBackward;

  /// Arrange menu: move the selection to the very back of the z-order.
  ///
  /// In en, this message translates to:
  /// **'Send to back'**
  String get arrangeSendToBack;

  /// Properties panel section label for the element's X/Y position.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get propertiesPosition;

  /// Properties panel section label for the element's width/height (also the report page size).
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get propertiesSize;

  /// Properties panel section label for a text element's content.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get propertiesText;

  /// Properties panel section label for a text element's unified value (literal text or a [field]/{ … } binding).
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get propertiesValue;

  /// Placeholder for the unified value input — a [field] token, a { … } template, or literal text.
  ///
  /// In en, this message translates to:
  /// **'[field] or text'**
  String get valueFieldHint;

  /// Accessible label / tooltip for the value input's suffix button that opens the data-source field picker.
  ///
  /// In en, this message translates to:
  /// **'Insert a data field'**
  String get valueFieldPickerTooltip;

  /// Placeholder of the search box at the top of the data-source field picker, which filters the listed fields by name.
  ///
  /// In en, this message translates to:
  /// **'Search fields'**
  String get fieldPickerSearchHint;

  /// Shown in the data-source field picker when no field name matches the search text.
  ///
  /// In en, this message translates to:
  /// **'No matching fields'**
  String get fieldPickerNoMatches;

  /// Tooltip for the value field's fx button that opens the expression editor.
  ///
  /// In en, this message translates to:
  /// **'Build an expression'**
  String get valueFieldFxTooltip;

  /// Title of the expression editor dialog.
  ///
  /// In en, this message translates to:
  /// **'Expression'**
  String get exprEditorTitle;

  /// Label for the fields palette in the expression editor.
  ///
  /// In en, this message translates to:
  /// **'Fields'**
  String get exprEditorFieldsLabel;

  /// Label for the functions palette in the expression editor.
  ///
  /// In en, this message translates to:
  /// **'Functions'**
  String get exprEditorFunctionsLabel;

  /// Placeholder of the search box over the palettes of the expression editor, which filters fields by name and functions by name and description.
  ///
  /// In en, this message translates to:
  /// **'Search fields and functions'**
  String get exprEditorSearchHint;

  /// Shown in the expression editor when neither a field nor a function matches the search text.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches'**
  String get exprEditorNoMatches;

  /// One-line description of the UPPER function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The text in capital letters'**
  String get exprFnUpper;

  /// One-line description of the LOWER function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The text in small letters'**
  String get exprFnLower;

  /// One-line description of the TRIM function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The text without spaces at either end'**
  String get exprFnTrim;

  /// One-line description of the LENGTH function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'How many characters the text has'**
  String get exprFnLength;

  /// One-line description of the CONCAT function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The values joined into one text'**
  String get exprFnConcat;

  /// One-line description of the SUBSTRING function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'Part of a text; the first character is at 0'**
  String get exprFnSubstring;

  /// One-line description of the FORMAT function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'A number or date written in a pattern, as “#,##0.00”'**
  String get exprFnFormat;

  /// One-line description of the REPLACE function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The text with every “from” changed to “to”'**
  String get exprFnReplace;

  /// One-line description of the PADLEFT function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'Filled on the left up to a width, as 000042'**
  String get exprFnPadLeft;

  /// One-line description of the PADRIGHT function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'Filled on the right up to a width'**
  String get exprFnPadRight;

  /// One-line description of the WORDS function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'A whole number in words'**
  String get exprFnWords;

  /// One-line description of the MONEYWORDS function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'An amount in words, with its currency, as “EUR”'**
  String get exprFnMoneyWords;

  /// One-line description of the ROMAN function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'A whole number as a Roman numeral, as XIV'**
  String get exprFnRoman;

  /// One-line description of the ABS function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The number without its sign'**
  String get exprFnAbs;

  /// One-line description of the ROUND function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'Rounded to a number of decimal places'**
  String get exprFnRound;

  /// One-line description of the CEIL function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'Rounded up to a whole number'**
  String get exprFnCeil;

  /// One-line description of the FLOOR function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'Rounded down to a whole number'**
  String get exprFnFloor;

  /// One-line description of the MIN function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The smallest of the numbers'**
  String get exprFnMin;

  /// One-line description of the MAX function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The largest of the numbers'**
  String get exprFnMax;

  /// One-line description of the IF function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'One of two values, by a condition'**
  String get exprFnIf;

  /// One-line description of the COALESCE function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The first value that is not empty'**
  String get exprFnCoalesce;

  /// One-line description of the ISNULL function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'Whether the value is missing'**
  String get exprFnIsNull;

  /// One-line description of the IIF function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The value after the first condition that is true'**
  String get exprFnIif;

  /// One-line description of the INRANGE function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'Whether a value is at least “from” and below “to”'**
  String get exprFnInRange;

  /// One-line description of the CONTAINS function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'Whether the text has the part in it'**
  String get exprFnContains;

  /// One-line description of the STARTSWITH function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'Whether the text begins with the part'**
  String get exprFnStartsWith;

  /// One-line description of the ENDSWITH function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'Whether the text ends with the part'**
  String get exprFnEndsWith;

  /// One-line description of the ADDDAYS function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The date a number of days later, as a due date'**
  String get exprFnAddDays;

  /// One-line description of the ADDMONTHS function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The date a number of months later'**
  String get exprFnAddMonths;

  /// One-line description of the ADDYEARS function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The date a number of years later'**
  String get exprFnAddYears;

  /// One-line description of the GETDAY function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The day of the month, 1 to 31'**
  String get exprFnGetDay;

  /// One-line description of the GETMONTH function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The month of the date, 1 to 12'**
  String get exprFnGetMonth;

  /// One-line description of the GETYEAR function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The year of the date'**
  String get exprFnGetYear;

  /// One-line description of the DATEDIFFDAY function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'How many days lie between two dates'**
  String get exprFnDateDiffDay;

  /// One-line description of the DATEDIFFMONTH function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'How many month changes lie between two dates'**
  String get exprFnDateDiffMonth;

  /// One-line description of the SUM function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The total over the rows'**
  String get exprFnSum;

  /// One-line description of the AVG function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The average over the rows'**
  String get exprFnAvg;

  /// One-line description of the COUNT function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'How many rows have a value'**
  String get exprFnCount;

  /// One-line description of the MIN function over rows in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The smallest value in the rows'**
  String get exprFnMinOfRows;

  /// One-line description of the MAX function over rows in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The largest value in the rows'**
  String get exprFnMaxOfRows;

  /// One-line description of the CARRIED function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The total up to the end of this page'**
  String get exprFnCarried;

  /// One-line description of the BROUGHT function in the expression editor palette.
  ///
  /// In en, this message translates to:
  /// **'The total before this page'**
  String get exprFnBrought;

  /// Label for the string-functions group in the expression editor.
  ///
  /// In en, this message translates to:
  /// **'String'**
  String get exprGroupString;

  /// Label for the math-functions group in the expression editor.
  ///
  /// In en, this message translates to:
  /// **'Math'**
  String get exprGroupMath;

  /// Label for the logic-functions group in the expression editor.
  ///
  /// In en, this message translates to:
  /// **'Logic'**
  String get exprGroupLogic;

  /// Label for the date-functions group in the expression editor.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get exprGroupDate;

  /// Label for the aggregate-functions group in the expression editor.
  ///
  /// In en, this message translates to:
  /// **'Aggregate'**
  String get exprGroupAggregate;

  /// Label for the group of functions that total a page or carry a total to the next one, in the expression editor.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get exprGroupPage;

  /// Label for the group of functions added by the host application in the expression editor.
  ///
  /// In en, this message translates to:
  /// **'Application'**
  String get exprGroupHost;

  /// Status shown when the expression is valid.
  ///
  /// In en, this message translates to:
  /// **'Valid'**
  String get exprStatusValid;

  /// Status shown when the expression has a syntax error.
  ///
  /// In en, this message translates to:
  /// **'Incomplete or invalid expression'**
  String get exprStatusSyntaxError;

  /// Status shown when the expression references an out-of-scope field.
  ///
  /// In en, this message translates to:
  /// **'Field not in the data source: {name}'**
  String exprStatusUnresolved(String name);

  /// Status shown when the expression calls a function that does not exist.
  ///
  /// In en, this message translates to:
  /// **'Unknown function: {name}'**
  String exprStatusUnknownFunction(String name);

  /// Cancel button in the expression editor.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get exprEditorCancel;

  /// Insert button in the expression editor that commits the expression.
  ///
  /// In en, this message translates to:
  /// **'Insert'**
  String get exprEditorInsert;

  /// Properties panel section label for a text element's number/date display format.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get propertiesFormat;

  /// Placeholder for the format input (an ICU number/date pattern).
  ///
  /// In en, this message translates to:
  /// **'e.g. #,##0.00'**
  String get formatHint;

  /// Accessible label/tooltip for the Format field's preset-picker suffix button.
  ///
  /// In en, this message translates to:
  /// **'Choose a format preset'**
  String get formatPresetPickerTooltip;

  /// Format preset that clears the format (unformatted).
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get formatPresetNone;

  /// Format preset for a grouped integer, e.g. 1,234.
  ///
  /// In en, this message translates to:
  /// **'Integer'**
  String get formatPresetInteger;

  /// Format preset for a grouped number with two decimals, e.g. 1,234.50.
  ///
  /// In en, this message translates to:
  /// **'Decimal'**
  String get formatPresetDecimal;

  /// Format preset for a currency amount.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get formatPresetCurrency;

  /// Format preset for a percentage.
  ///
  /// In en, this message translates to:
  /// **'Percent'**
  String get formatPresetPercent;

  /// Format preset for a date, e.g. 2026-06-11.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get formatPresetDate;

  /// Format preset for a date and time, e.g. 2026-06-11 14:30.
  ///
  /// In en, this message translates to:
  /// **'Date & time'**
  String get formatPresetDateTime;

  /// Rendered in place of a binding whose field is not in the data source.
  ///
  /// In en, this message translates to:
  /// **'#ERROR'**
  String get errorUnresolvedToken;

  /// Properties panel section label for an element's data binding.
  ///
  /// In en, this message translates to:
  /// **'Binding'**
  String get propertiesBinding;

  /// Properties panel section label for the selected group band's group settings.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get propertiesGroup;

  /// Inspector label for a group's display name (editable).
  ///
  /// In en, this message translates to:
  /// **'Group name'**
  String get propertiesGroupName;

  /// Properties panel toggle label: start each group instance on a new page.
  ///
  /// In en, this message translates to:
  /// **'Start on new page'**
  String get propertiesGroupNewPage;

  /// Properties panel label for a group's grouping-key expression.
  ///
  /// In en, this message translates to:
  /// **'Group key'**
  String get propertiesGroupKey;

  /// Properties panel toggle label: keep a group's whole instance on one page.
  ///
  /// In en, this message translates to:
  /// **'Keep together'**
  String get propertiesGroupKeepTogether;

  /// Properties panel toggle label: reprint a group header atop each continuation page.
  ///
  /// In en, this message translates to:
  /// **'Reprint header on each page'**
  String get propertiesGroupReprintHeader;

  /// Read-only hint shown when a group row is selected and the group HAS a header band: the header is the carrier band where the group's name, key and pagination switches are edited (2026-06-14 design note).
  ///
  /// In en, this message translates to:
  /// **'Edit page & group settings on the group header band.'**
  String get propertiesGroupOnHeaderHint;

  /// Read-only hint shown when a group row is selected and the group has NO header band: its footer is then the carrier band where the group's name, key and pagination switches are edited.
  ///
  /// In en, this message translates to:
  /// **'Edit page & group settings on the group footer band.'**
  String get propertiesGroupOnFooterHint;

  /// Properties panel header label for a selected detail scope.
  ///
  /// In en, this message translates to:
  /// **'Scope'**
  String get propertiesScope;

  /// Outline row action: move a per-row band up within its scope.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get outlineMoveUp;

  /// Outline row action: move a per-row band down within its scope.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get outlineMoveDown;

  /// Outline row action: remove a band.
  ///
  /// In en, this message translates to:
  /// **'Remove band'**
  String get outlineRemove;

  /// Outline row action: relocate a band to a different slot, changing its type.
  ///
  /// In en, this message translates to:
  /// **'Change band type'**
  String get outlineRetype;

  /// Outline row action: add a per-row band to a scope.
  ///
  /// In en, this message translates to:
  /// **'Add band'**
  String get outlineAddBand;

  /// Outline scope '+' menu: add a nested list (a child collection rendered master/detail).
  ///
  /// In en, this message translates to:
  /// **'Add list'**
  String get outlineAddList;

  /// Outline scope '+' menu: add a group level (split the same records by a key).
  ///
  /// In en, this message translates to:
  /// **'Add group'**
  String get outlineAddGroup;

  /// Outline row action: add a group header band.
  ///
  /// In en, this message translates to:
  /// **'Add header'**
  String get outlineAddHeader;

  /// Outline row action: add a group footer band.
  ///
  /// In en, this message translates to:
  /// **'Add footer'**
  String get outlineAddFooter;

  /// Outline scope '+' menu: add the band printed once after the rows of a nested list.
  ///
  /// In en, this message translates to:
  /// **'Add list footer'**
  String get outlineAddListFooter;

  /// Label of the footer band of a nested list, in the outline, the inspector and on the canvas.
  ///
  /// In en, this message translates to:
  /// **'List Footer'**
  String get bandListFooter;

  /// Placeholder for the text binding input (a field reference or a full expression).
  ///
  /// In en, this message translates to:
  /// **'Field or expression'**
  String get bindingExpressionHint;

  /// Placeholder for the image binding input (the data field supplying the picture).
  ///
  /// In en, this message translates to:
  /// **'Field name'**
  String get bindingImageFieldHint;

  /// Accessible name / tooltip for the button that clears an element's data binding.
  ///
  /// In en, this message translates to:
  /// **'Clear binding'**
  String get bindingClearTooltip;

  /// Placeholder for the band collection-binding input (the nested-collection field this band iterates, for master/detail).
  ///
  /// In en, this message translates to:
  /// **'Collection field'**
  String get bindingCollectionHint;

  /// Accessible name / tooltip for the suffix button that opens a menu of in-scope data fields to fill a binding input.
  ///
  /// In en, this message translates to:
  /// **'Select a field'**
  String get bindingFieldPickerTooltip;

  /// Shown under a binding whose field is missing from, or out of scope in, the attached data source.
  ///
  /// In en, this message translates to:
  /// **'Field not found in the data source'**
  String get bindingUnresolved;

  /// Properties panel field label for a band's height.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get propertiesHeight;

  /// Properties panel section label for the report page information.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get propertiesPage;

  /// Properties panel read-only field label for the report page margins.
  ///
  /// In en, this message translates to:
  /// **'Margins'**
  String get propertiesMargins;

  /// Properties panel label for the paper-size picker in the PAGE section.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get propertiesPaper;

  /// Paper-size / margin value shown when the page matches no standard preset.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get propertiesCustom;

  /// Properties panel field label for a custom page width.
  ///
  /// In en, this message translates to:
  /// **'Width'**
  String get propertiesWidth;

  /// Accessible label for the paper-size picker button.
  ///
  /// In en, this message translates to:
  /// **'Choose a paper size'**
  String get paperPickerTooltip;

  /// Page orientation: taller than wide.
  ///
  /// In en, this message translates to:
  /// **'Portrait'**
  String get orientationPortrait;

  /// Page orientation: wider than tall.
  ///
  /// In en, this message translates to:
  /// **'Landscape'**
  String get orientationLandscape;

  /// Paper-size picker entry for thermal roll paper of the given width in millimetres, e.g. 'Roll 80 mm'. The page grows to fit its content.
  ///
  /// In en, this message translates to:
  /// **'Roll {width} mm'**
  String paperRoll(int width);

  /// Properties panel switch: lay the report out on roll paper, each page as long as its content instead of a fixed sheet height.
  ///
  /// In en, this message translates to:
  /// **'Continuous (roll) page'**
  String get pageContinuous;

  /// Margin preset name: the ~1 cm default on all four sides.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get marginPresetNormal;

  /// Margin preset name: ~0.5 cm on all four sides.
  ///
  /// In en, this message translates to:
  /// **'Narrow'**
  String get marginPresetNarrow;

  /// Margin preset name: ~2 cm on all four sides.
  ///
  /// In en, this message translates to:
  /// **'Wide'**
  String get marginPresetWide;

  /// Margin preset name: zero margins, flush to the page edge.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get marginPresetNone;

  /// Accessible label for the margin-preset picker button.
  ///
  /// In en, this message translates to:
  /// **'Choose margins'**
  String get marginPickerTooltip;

  /// Properties panel field label for the left page margin.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get propertiesMarginLeft;

  /// Properties panel field label for the top page margin.
  ///
  /// In en, this message translates to:
  /// **'Top'**
  String get propertiesMarginTop;

  /// Properties panel field label for the right page margin.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get propertiesMarginRight;

  /// Properties panel field label for the bottom page margin.
  ///
  /// In en, this message translates to:
  /// **'Bottom'**
  String get propertiesMarginBottom;

  /// The report root: the Outline tree root row and the Properties panel header when the report itself is selected.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get reportLabel;

  /// Properties panel section label for the report's primary Name property (the report/template name).
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get propertiesName;

  /// Placeholder shown in the report Name field when the report has no name yet.
  ///
  /// In en, this message translates to:
  /// **'Report name'**
  String get reportNameHint;

  /// Properties panel empty state shown when nothing is selected.
  ///
  /// In en, this message translates to:
  /// **'Select an object to edit its properties.'**
  String get propertiesEmptyHint;

  /// Properties panel state shown when several elements are selected at once.
  ///
  /// In en, this message translates to:
  /// **'{count} elements selected'**
  String propertiesMultiSelected(int count);

  /// Element type name (accessibility / outline) for a text element.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get elementTypeText;

  /// Element type name (accessibility / outline) for a shape element.
  ///
  /// In en, this message translates to:
  /// **'Shape'**
  String get elementTypeShape;

  /// Element type name (accessibility / outline) for an image element.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get elementTypeImage;

  /// Element type name (accessibility / outline) for a barcode element.
  ///
  /// In en, this message translates to:
  /// **'Barcode'**
  String get elementTypeBarcode;

  /// Element type name (accessibility / outline) fallback for an unknown element type.
  ///
  /// In en, this message translates to:
  /// **'Element'**
  String get elementTypeGeneric;

  /// Accessible name for an element's hit region on the canvas, e.g. 'Text element heading1'.
  ///
  /// In en, this message translates to:
  /// **'{type} element {id}'**
  String elementSemanticLabel(String type, String id);

  /// Accessible name for the top-left element resize handle.
  ///
  /// In en, this message translates to:
  /// **'Resize top-left corner'**
  String get resizeHandleTopLeft;

  /// Accessible name for the top-edge element resize handle.
  ///
  /// In en, this message translates to:
  /// **'Resize top edge'**
  String get resizeHandleTop;

  /// Accessible name for the top-right element resize handle.
  ///
  /// In en, this message translates to:
  /// **'Resize top-right corner'**
  String get resizeHandleTopRight;

  /// Accessible name for the right-edge element resize handle.
  ///
  /// In en, this message translates to:
  /// **'Resize right edge'**
  String get resizeHandleRight;

  /// Accessible name for the bottom-right element resize handle.
  ///
  /// In en, this message translates to:
  /// **'Resize bottom-right corner'**
  String get resizeHandleBottomRight;

  /// Accessible name for the bottom-edge element resize handle.
  ///
  /// In en, this message translates to:
  /// **'Resize bottom edge'**
  String get resizeHandleBottom;

  /// Accessible name for the bottom-left element resize handle.
  ///
  /// In en, this message translates to:
  /// **'Resize bottom-left corner'**
  String get resizeHandleBottomLeft;

  /// Accessible name for the left-edge element resize handle.
  ///
  /// In en, this message translates to:
  /// **'Resize left edge'**
  String get resizeHandleLeft;

  /// Accessible name for the band height resize handle.
  ///
  /// In en, this message translates to:
  /// **'Resize band height'**
  String get resizeBandHandle;

  /// Accessible name and tooltip of the touch-only canvas toggle: while it is on, a tap adds an element to the selection or removes it.
  ///
  /// In en, this message translates to:
  /// **'Select multiple'**
  String get canvasMultiSelect;

  /// Tooltip + accessible name of the report preview's back button, which returns to wherever the preview was opened from (the designer).
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get previewBack;

  /// Tooltip + accessible name of the report preview's previous-page navigation button.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get previewPreviousPage;

  /// Tooltip + accessible name of the report preview's next-page navigation button.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get previewNextPage;

  /// The report preview's page-position indicator between the navigation buttons, e.g. 'Page 2 of 5'.
  ///
  /// In en, this message translates to:
  /// **'Page {current} of {total}'**
  String previewPageIndicator(int current, int total);

  /// Menu item in the report preview's page-indicator dropdown: jump to the first page.
  ///
  /// In en, this message translates to:
  /// **'First page'**
  String get previewFirstPage;

  /// Menu item in the report preview's page-indicator dropdown: jump to the last page.
  ///
  /// In en, this message translates to:
  /// **'Last page'**
  String get previewLastPage;

  /// Label + placeholder for the report preview page-indicator dropdown's jump-to-page number field.
  ///
  /// In en, this message translates to:
  /// **'Go to page'**
  String get previewGoToPage;

  /// Accessible name of the preview's page surface, describing its fit-to-width sizing.
  ///
  /// In en, this message translates to:
  /// **'Fit to width'**
  String get previewFitToWidth;

  /// Tooltip + accessible name of the report preview's export toolbar action; the host decides what export means (save dialog, share sheet, upload).
  ///
  /// In en, this message translates to:
  /// **'Export as PDF'**
  String get previewExport;

  /// Tooltip + accessible name of the report preview's print toolbar action.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get previewPrint;

  /// Tooltip + accessible name of the report preview's toolbar action that opens the page-thumbnail rail.
  ///
  /// In en, this message translates to:
  /// **'Show page thumbnails'**
  String get previewShowThumbnails;

  /// Tooltip + accessible name of the report preview's toolbar action that closes the page-thumbnail rail.
  ///
  /// In en, this message translates to:
  /// **'Hide page thumbnails'**
  String get previewHideThumbnails;

  /// Label + accessible name for the Designer segment of the unified toolbar's two-segment Designer|Preview workspace-mode switch.
  ///
  /// In en, this message translates to:
  /// **'Designer'**
  String get modeDesigner;

  /// Label + accessible name for the Preview segment of the unified toolbar's two-segment Designer|Preview workspace-mode switch.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get modePreview;

  /// Tooltip + accessible name for the inline-rename affordance beside the report name in the unified toolbar.
  ///
  /// In en, this message translates to:
  /// **'Rename report'**
  String get actionRenameTooltip;

  /// Accessible label for the inline report-name edit field opened by the rename affordance in the unified toolbar.
  ///
  /// In en, this message translates to:
  /// **'Report name'**
  String get renameFieldLabel;

  /// Properties panel section label for the shape form gallery shown when a shape element is selected.
  ///
  /// In en, this message translates to:
  /// **'Shape'**
  String get propertiesShape;

  /// Shape gallery thumbnail name: a straight line across the element's box.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get shapeFormLine;

  /// Shape gallery thumbnail name: a rectangle filling the element's box.
  ///
  /// In en, this message translates to:
  /// **'Rectangle'**
  String get shapeFormRectangle;

  /// Shape gallery thumbnail name: an ellipse inscribed in the element's box.
  ///
  /// In en, this message translates to:
  /// **'Ellipse'**
  String get shapeFormEllipse;

  /// Shape gallery thumbnail name: a triangle, apex at top-centre.
  ///
  /// In en, this message translates to:
  /// **'Triangle'**
  String get shapeFormTriangle;

  /// Shape gallery thumbnail name: a diamond touching the four edge midpoints.
  ///
  /// In en, this message translates to:
  /// **'Diamond'**
  String get shapeFormDiamond;

  /// Shape gallery thumbnail name: a regular, point-up pentagon.
  ///
  /// In en, this message translates to:
  /// **'Pentagon'**
  String get shapeFormPentagon;

  /// Shape gallery thumbnail name: a regular, point-up hexagon.
  ///
  /// In en, this message translates to:
  /// **'Hexagon'**
  String get shapeFormHexagon;

  /// Shape gallery thumbnail name: a five-point, point-up star.
  ///
  /// In en, this message translates to:
  /// **'Star'**
  String get shapeFormStar;

  /// Shape gallery thumbnail name: a right-pointing block arrow.
  ///
  /// In en, this message translates to:
  /// **'Arrow right'**
  String get shapeFormArrowRight;

  /// Shape gallery thumbnail name: a left-pointing block arrow.
  ///
  /// In en, this message translates to:
  /// **'Arrow left'**
  String get shapeFormArrowLeft;

  /// Shape gallery thumbnail name: an up-pointing block arrow.
  ///
  /// In en, this message translates to:
  /// **'Arrow up'**
  String get shapeFormArrowUp;

  /// Shape gallery thumbnail name: a down-pointing block arrow.
  ///
  /// In en, this message translates to:
  /// **'Arrow down'**
  String get shapeFormArrowDown;

  /// Shape gallery thumbnail name: a two-headed horizontal block arrow.
  ///
  /// In en, this message translates to:
  /// **'Double arrow'**
  String get shapeFormArrowDouble;

  /// Shape gallery thumbnail name: a right-pointing chevron band.
  ///
  /// In en, this message translates to:
  /// **'Chevron'**
  String get shapeFormChevron;

  /// Shape gallery thumbnail name: a rectangle with rounded corners.
  ///
  /// In en, this message translates to:
  /// **'Rounded rectangle'**
  String get shapeFormRoundRect;

  /// Properties panel section label for the text styling controls shown when a text element is selected.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get propertiesFont;

  /// Row label for the font-family picker in the Font section.
  ///
  /// In en, this message translates to:
  /// **'Family'**
  String get fontFamilyLabel;

  /// Accessible name for the font-family picker trigger.
  ///
  /// In en, this message translates to:
  /// **'Choose font family'**
  String get fontFamilyPickerTooltip;

  /// Picker label shown when an element uses the renderer default font and the built-in families are hidden from the picker.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get fontFamilyDefault;

  /// Picker entry for a stored font family that is not registered with the designer: the name is preserved but renders with the default font until repicked.
  ///
  /// In en, this message translates to:
  /// **'{family} (unavailable)'**
  String fontFamilyUnavailable(String family);

  /// Row label for the font-size field in the Font section.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get fontSizeLabel;

  /// Accessible name for the Bold style toggle.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get fontBoldTooltip;

  /// Accessible name for the Italic style toggle.
  ///
  /// In en, this message translates to:
  /// **'Italic'**
  String get fontItalicTooltip;

  /// Accessible name for the Underline style toggle.
  ///
  /// In en, this message translates to:
  /// **'Underline'**
  String get fontUnderlineTooltip;

  /// Accessible name for the left horizontal-alignment segment.
  ///
  /// In en, this message translates to:
  /// **'Align left'**
  String get alignLeftTooltip;

  /// Accessible name for the center horizontal-alignment segment.
  ///
  /// In en, this message translates to:
  /// **'Align center'**
  String get alignCenterTooltip;

  /// Accessible name for the right horizontal-alignment segment.
  ///
  /// In en, this message translates to:
  /// **'Align right'**
  String get alignRightTooltip;

  /// Accessible name for the justified horizontal-alignment segment.
  ///
  /// In en, this message translates to:
  /// **'Justify'**
  String get alignJustifyTooltip;

  /// Row label for a color editor (text color, barcode color) in the Properties panel.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get propertiesColor;

  /// Accessible name for a color-editor trigger that opens the swatch/hex popover.
  ///
  /// In en, this message translates to:
  /// **'Choose color'**
  String get colorPickerTooltip;

  /// Label for the hex color input inside the color popover.
  ///
  /// In en, this message translates to:
  /// **'Hex'**
  String get colorHexLabel;

  /// Color popover entry that clears an optional color (no fill / no outline).
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get colorNone;

  /// Accessible name of the black palette swatch.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get swatchBlack;

  /// Accessible name of the white palette swatch.
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get swatchWhite;

  /// Accessible name of the gray palette swatch.
  ///
  /// In en, this message translates to:
  /// **'Gray'**
  String get swatchGray;

  /// Accessible name of the light-gray palette swatch.
  ///
  /// In en, this message translates to:
  /// **'Silver'**
  String get swatchSilver;

  /// Accessible name of the red palette swatch.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get swatchRed;

  /// Accessible name of the orange palette swatch.
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get swatchOrange;

  /// Accessible name of the amber palette swatch.
  ///
  /// In en, this message translates to:
  /// **'Amber'**
  String get swatchAmber;

  /// Accessible name of the yellow palette swatch.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get swatchYellow;

  /// Accessible name of the green palette swatch.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get swatchGreen;

  /// Accessible name of the emerald palette swatch.
  ///
  /// In en, this message translates to:
  /// **'Emerald'**
  String get swatchEmerald;

  /// Accessible name of the teal palette swatch.
  ///
  /// In en, this message translates to:
  /// **'Teal'**
  String get swatchTeal;

  /// Accessible name of the cyan palette swatch.
  ///
  /// In en, this message translates to:
  /// **'Cyan'**
  String get swatchCyan;

  /// Accessible name of the blue palette swatch.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get swatchBlue;

  /// Accessible name of the indigo palette swatch.
  ///
  /// In en, this message translates to:
  /// **'Indigo'**
  String get swatchIndigo;

  /// Accessible name of the violet palette swatch.
  ///
  /// In en, this message translates to:
  /// **'Violet'**
  String get swatchViolet;

  /// Accessible name of the pink palette swatch.
  ///
  /// In en, this message translates to:
  /// **'Pink'**
  String get swatchPink;

  /// Properties panel section label for the fill/outline controls shown when a shape element is selected.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get propertiesAppearance;

  /// Row label for a shape's fill-color editor in the Appearance section.
  ///
  /// In en, this message translates to:
  /// **'Fill'**
  String get propertiesFill;

  /// Row label for a shape's outline-color editor in the Appearance section.
  ///
  /// In en, this message translates to:
  /// **'Outline'**
  String get propertiesOutline;

  /// Row label for a shape's outline-width field in the Appearance section.
  ///
  /// In en, this message translates to:
  /// **'Width'**
  String get propertiesOutlineWidth;

  /// Inspector section label for the collection a detail band iterates.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get propertiesList;

  /// Read-only inspector value: the root detail band iterates the records themselves (no collection field).
  ///
  /// In en, this message translates to:
  /// **'Main dataset (root)'**
  String get propertiesListRootSource;

  /// Inline warning when a nested list scope has no collection field bound.
  ///
  /// In en, this message translates to:
  /// **'List is not bound to a collection field'**
  String get bindingCollectionMissing;

  /// Data Source collection field action: create a nested list bound to this collection.
  ///
  /// In en, this message translates to:
  /// **'Add as list'**
  String get dataSourceAddList;

  /// Data Source scalar field action: create a group level keyed to this field.
  ///
  /// In en, this message translates to:
  /// **'Add as group'**
  String get dataSourceAddGroup;

  /// Outline label for a nested list scope bound to a collection field.
  ///
  /// In en, this message translates to:
  /// **'List: {field}'**
  String outlineListLabel(String field);

  /// Outline label for a nested list scope with no collection field bound yet.
  ///
  /// In en, this message translates to:
  /// **'List (unbound)'**
  String get outlineListUnbound;

  /// Fallback label for a crosstab (pivot grid) with no author-given name, shown in the Outline row and the canvas placeholder block.
  ///
  /// In en, this message translates to:
  /// **'Crosstab'**
  String get crosstabLabel;

  /// Outline scope plus-menu entry that adds a crosstab (pivot grid) to the report body (spec B).
  ///
  /// In en, this message translates to:
  /// **'Add crosstab'**
  String get outlineAddCrosstab;

  /// Data-source option meaning the crosstab folds the enclosing scope's own rows rather than a nested collection.
  ///
  /// In en, this message translates to:
  /// **'(rows of this scope)'**
  String get crosstabScopeRows;

  /// Tooltip on the Outline move-up action for a crosstab. States the position rule: a crosstab above the first row-producing sibling prints once before the row loop.
  ///
  /// In en, this message translates to:
  /// **'Move up — above the first band a crosstab prints once, before the rows'**
  String get crosstabMoveUpHint;

  /// Tooltip on the Outline move-down action for a crosstab. States the position rule: a crosstab below the bands prints once after the row loop.
  ///
  /// In en, this message translates to:
  /// **'Move down — below the bands a crosstab prints once, after the rows'**
  String get crosstabMoveDownHint;

  /// Properties section heading for a crosstab's row-axis levels, outermost first.
  ///
  /// In en, this message translates to:
  /// **'Row groups'**
  String get crosstabRowGroups;

  /// Properties section heading for a crosstab's column-axis levels, outermost first.
  ///
  /// In en, this message translates to:
  /// **'Column groups'**
  String get crosstabColumnGroups;

  /// Properties section heading for a crosstab's measures, in column order.
  ///
  /// In en, this message translates to:
  /// **'Measures'**
  String get crosstabMeasures;

  /// Properties section heading for a crosstab's size metrics (column widths, row heights, indent).
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get crosstabLayout;

  /// Menu label that appends an axis level to a crosstab's row or column axis.
  ///
  /// In en, this message translates to:
  /// **'Add level'**
  String get crosstabAddLevel;

  /// Menu label that appends a measure to a crosstab.
  ///
  /// In en, this message translates to:
  /// **'Add measure'**
  String get crosstabAddMeasure;

  /// Field label for a crosstab axis level's key ordering.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get crosstabSort;

  /// Crosstab axis sort mode: ascending by the typed group key.
  ///
  /// In en, this message translates to:
  /// **'Ascending'**
  String get crosstabSortAscending;

  /// Crosstab axis sort mode: descending by the typed group key.
  ///
  /// In en, this message translates to:
  /// **'Descending'**
  String get crosstabSortDescending;

  /// Crosstab axis sort mode: the order keys were first seen while folding rows.
  ///
  /// In en, this message translates to:
  /// **'Data order'**
  String get crosstabSortDataOrder;

  /// Switch label for whether a crosstab axis level emits a subtotal (on the outermost level, the grand total).
  ///
  /// In en, this message translates to:
  /// **'Show total'**
  String get crosstabShowTotal;

  /// Field label overriding a crosstab subtotal's printed text; blank uses the default.
  ///
  /// In en, this message translates to:
  /// **'Total label'**
  String get crosstabTotalLabel;

  /// Field label for how a crosstab measure's per-row values fold into a cell.
  ///
  /// In en, this message translates to:
  /// **'Aggregate'**
  String get crosstabAggregate;

  /// Crosstab metric: width of the row-label column, repeated in every horizontal slice.
  ///
  /// In en, this message translates to:
  /// **'Row label width'**
  String get crosstabRowLabelWidth;

  /// Crosstab metric: horizontal indent applied per row-axis depth level.
  ///
  /// In en, this message translates to:
  /// **'Row label indent'**
  String get crosstabRowLabelIndent;

  /// Crosstab metric: width of one measure column.
  ///
  /// In en, this message translates to:
  /// **'Measure column width'**
  String get crosstabMeasureColumnWidth;

  /// Crosstab metric: height of a data or total row.
  ///
  /// In en, this message translates to:
  /// **'Row height'**
  String get crosstabRowHeight;

  /// Crosstab metric: height of one column-header row.
  ///
  /// In en, this message translates to:
  /// **'Header row height'**
  String get crosstabHeaderRowHeight;

  /// Inline warning shown when a crosstab's minimum width (row-label column plus one column per measure) exceeds the printable body width.
  ///
  /// In en, this message translates to:
  /// **'Wider than the page body'**
  String get crosstabTooWide;

  /// Properties section label for the crosstab header-cell text and box style (spec C).
  ///
  /// In en, this message translates to:
  /// **'Header cells'**
  String get crosstabStyleHeader;

  /// Properties section label for the crosstab data-cell text and box style (spec C).
  ///
  /// In en, this message translates to:
  /// **'Data cells'**
  String get crosstabStyleCells;

  /// Properties section label for the crosstab subtotal and grand-total cell style (spec C).
  ///
  /// In en, this message translates to:
  /// **'Total cells'**
  String get crosstabStyleTotals;

  /// Tooltip on the action clearing one crosstab style role back to inherited (spec C).
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get crosstabStyleReset;

  /// Hint shown beside a crosstab style role whose slots are unset and therefore inherited (spec C).
  ///
  /// In en, this message translates to:
  /// **'Inherited'**
  String get crosstabStyleInherited;

  /// Sub-label in a crosstab measure card for that measure's own cell text and box style (spec C).
  ///
  /// In en, this message translates to:
  /// **'Cell override'**
  String get crosstabMeasureStyle;

  /// Tooltip on a descendant (↳) field chip in the expression editor palette. Explains that the field is from a child collection and is only valid inside an aggregate call.
  ///
  /// In en, this message translates to:
  /// **'Descendant field — valid inside an aggregate like SUM(…)'**
  String get exprEditorDeeperFieldHint;

  /// Properties section heading for a detail band's multi-column label grid.
  ///
  /// In en, this message translates to:
  /// **'Column Layout'**
  String get propertiesColumnLayout;

  /// Button: turn the selected detail band into a multi-column label sheet.
  ///
  /// In en, this message translates to:
  /// **'Add column layout'**
  String get propertiesColumnLayoutAdd;

  /// Tooltip on the disabled Add-column-layout button when the report is not a pure single-detail body.
  ///
  /// In en, this message translates to:
  /// **'Requires a single detail band with no title, summary, groups, or footer.'**
  String get propertiesColumnLayoutAddDisabled;

  /// Button: clear the column layout, restoring a plain detail band.
  ///
  /// In en, this message translates to:
  /// **'Remove column layout'**
  String get propertiesColumnLayoutRemove;

  /// Label for the number-of-columns field in the Column Layout section.
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get propertiesColumnCount;

  /// Label for the per-column (cell) width field, in points.
  ///
  /// In en, this message translates to:
  /// **'Column width'**
  String get propertiesColumnWidth;

  /// Label for the horizontal gutter-between-columns field, in points.
  ///
  /// In en, this message translates to:
  /// **'Column spacing'**
  String get propertiesColumnSpacing;

  /// Label for the vertical gap-between-label-rows field, in points.
  ///
  /// In en, this message translates to:
  /// **'Row spacing'**
  String get propertiesRowSpacing;

  /// Notice shown when a band carries a column layout but the report shape no longer satisfies the activation gate.
  ///
  /// In en, this message translates to:
  /// **'Column layout is inactive: the report isn\'t a single detail band.'**
  String get propertiesColumnLayoutInactive;

  /// Friendly column-layout error: the column count is below one.
  ///
  /// In en, this message translates to:
  /// **'Add at least one column.'**
  String get propertiesColumnErrTooFew;

  /// Friendly column-layout error: a non-positive width or negative spacing.
  ///
  /// In en, this message translates to:
  /// **'Column width must be greater than zero, and spacing can\'t be negative.'**
  String get propertiesColumnErrDimensions;

  /// Friendly column-layout error: the grid is wider than the page body.
  ///
  /// In en, this message translates to:
  /// **'The columns don\'t fit the page width — reduce the column count or width.'**
  String get propertiesColumnErrGridTooWide;

  /// Friendly column-layout error: the label height exceeds the page body, so no rows fit.
  ///
  /// In en, this message translates to:
  /// **'The label is taller than the page — reduce the band height so a row fits.'**
  String get propertiesColumnErrLabelTooTall;

  /// Friendly column-layout warning: how many elements overflow the column (cell) width and will be clipped.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 element extends past the column and will be clipped.} other{{count} elements extend past the column and will be clipped.}}'**
  String propertiesColumnElementsClipped(int count);

  /// Properties panel section label for the barcode-specific settings (symbology, data, etc.).
  ///
  /// In en, this message translates to:
  /// **'Barcode'**
  String get propertiesBarcode;

  /// Barcode symbology picker label
  ///
  /// In en, this message translates to:
  /// **'Symbology'**
  String get propertiesSymbology;

  /// Auto-detect symbology option
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get barcodeSymbologyAuto;

  /// Barcode literal/field data label
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get propertiesBarcodeData;

  /// Use a literal barcode value
  ///
  /// In en, this message translates to:
  /// **'Literal'**
  String get barcodeDataLiteral;

  /// Bind the barcode value to a field
  ///
  /// In en, this message translates to:
  /// **'Field'**
  String get barcodeDataField;

  /// Toggle human-readable text under 1D barcodes
  ///
  /// In en, this message translates to:
  /// **'Show text'**
  String get barcodeShowText;

  /// Toggle the barcode quiet-zone margin
  ///
  /// In en, this message translates to:
  /// **'Quiet zone'**
  String get barcodeQuietZone;

  /// QR error-correction level label
  ///
  /// In en, this message translates to:
  /// **'Error correction'**
  String get barcodeEccLevel;

  /// Inline hint: data invalid for the chosen symbology
  ///
  /// In en, this message translates to:
  /// **'Value is not valid for this symbology'**
  String get barcodeInvalidValue;

  /// Inline hint showing the inferred symbology
  ///
  /// In en, this message translates to:
  /// **'Auto → {symbology}'**
  String barcodeAutoInferred(String symbology);

  /// Element type name (accessibility / outline) for a chart element.
  ///
  /// In en, this message translates to:
  /// **'Chart'**
  String get elementTypeChart;

  /// Properties panel section label for the chart-specific settings.
  ///
  /// In en, this message translates to:
  /// **'Chart'**
  String get propertiesChart;

  /// Chart properties: chart type picker label (Bar / Line / Pie).
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get propertiesChartType;

  /// Chart type option: bar chart.
  ///
  /// In en, this message translates to:
  /// **'Bar'**
  String get chartTypeBar;

  /// Chart type option: line chart.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get chartTypeLine;

  /// Chart type option: pie chart.
  ///
  /// In en, this message translates to:
  /// **'Pie'**
  String get chartTypePie;

  /// Chart properties: the collection field the chart iterates to build its series.
  ///
  /// In en, this message translates to:
  /// **'Collection'**
  String get propertiesChartCollection;

  /// Chart properties: the numeric field (or expression) plotted as the series value.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get propertiesChartValue;

  /// Chart properties: the field (or expression) used as the category / X-axis label.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get propertiesChartCategory;

  /// Chart properties: optional chart title rendered above the chart.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get propertiesChartTitle;

  /// Chart properties toggle: show/hide the chart axes.
  ///
  /// In en, this message translates to:
  /// **'Show axes'**
  String get propertiesChartShowAxes;

  /// Chart properties toggle: show/hide per-data-point value labels.
  ///
  /// In en, this message translates to:
  /// **'Value labels'**
  String get propertiesChartShowValueLabels;

  /// Chart properties toggle: show/hide the series legend.
  ///
  /// In en, this message translates to:
  /// **'Legend'**
  String get propertiesChartShowLegend;

  /// Chart properties: series color picker.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get propertiesChartColor;

  /// Properties panel toggle label for the element/band visibility switch.
  ///
  /// In en, this message translates to:
  /// **'Visible'**
  String get propertiesVisible;

  /// Properties panel label for the boolean-expression that controls visibility.
  ///
  /// In en, this message translates to:
  /// **'Visible when'**
  String get propertiesVisibleWhen;

  /// Accessible name / tooltip for the button that clears the visibility expression, reverting to the static toggle.
  ///
  /// In en, this message translates to:
  /// **'Clear visibility expression'**
  String get propertiesVisibleClear;

  /// Properties panel toggle label: off makes the element design-only, shown in the designer and preview but left out of the PDF, PNG and print job.
  ///
  /// In en, this message translates to:
  /// **'Print this element'**
  String get propertiesPrintable;

  /// Properties panel section label for the report watermark.
  ///
  /// In en, this message translates to:
  /// **'Watermark'**
  String get propertiesWatermark;

  /// Toggle that turns the report watermark on or off.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get watermarkEnable;

  /// Label for the watermark's text content.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get watermarkText;

  /// Label for the watermark text color picker.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get watermarkColor;

  /// Label for the watermark text font size field.
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get watermarkFontSize;

  /// Label for the watermark opacity field (0 to 1).
  ///
  /// In en, this message translates to:
  /// **'Opacity'**
  String get watermarkOpacity;

  /// Label for the watermark rotation angle field, in degrees.
  ///
  /// In en, this message translates to:
  /// **'Angle'**
  String get watermarkAngle;

  /// Default text inserted when a watermark is first enabled.
  ///
  /// In en, this message translates to:
  /// **'DRAFT'**
  String get watermarkDefaultText;

  /// Read-only note shown when the report has an image watermark, which the designer cannot edit.
  ///
  /// In en, this message translates to:
  /// **'Image watermark (set outside the designer)'**
  String get watermarkImageExternal;
}

class _JetPrintLocalizationsDelegate
    extends LocalizationsDelegate<JetPrintLocalizations> {
  const _JetPrintLocalizationsDelegate();

  @override
  Future<JetPrintLocalizations> load(Locale locale) {
    return SynchronousFuture<JetPrintLocalizations>(
        lookupJetPrintLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_JetPrintLocalizationsDelegate old) => false;
}

JetPrintLocalizations lookupJetPrintLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return JetPrintLocalizationsDe();
    case 'en':
      return JetPrintLocalizationsEn();
    case 'tr':
      return JetPrintLocalizationsTr();
  }

  throw FlutterError(
      'JetPrintLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
