// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'jet_print_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class JetPrintLocalizationsEn extends JetPrintLocalizations {
  JetPrintLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get reportTitlePlaceholder => 'Untitled report';

  @override
  String get actionPreview => 'Preview';

  @override
  String get actionPreviewTooltip => 'Preview the report';

  @override
  String get actionSave => 'Save';

  @override
  String get actionSaveTooltip => 'Save the report';

  @override
  String get actionExport => 'Export';

  @override
  String get actionExportTooltip => 'Export the report';

  @override
  String get actionOpen => 'Open';

  @override
  String get actionOpenTooltip => 'Open a report';

  @override
  String get actionUndoTooltip => 'Undo';

  @override
  String get actionRedoTooltip => 'Redo';

  @override
  String get actionZoomInTooltip => 'Zoom in';

  @override
  String get actionZoomOutTooltip => 'Zoom out';

  @override
  String get actionZoomFieldTooltip =>
      'Zoom level — type a percentage, or pick a preset or fit mode';

  @override
  String get actionZoomFitTooltip => 'Fit to width';

  @override
  String get menuZoomFitWidth => 'Fit width';

  @override
  String get menuZoomFitPage => 'Fit page';

  @override
  String get toggleGridTooltip => 'Show grid';

  @override
  String get toggleRulerTooltip => 'Show rulers';

  @override
  String get toggleSnapTooltip => 'Snap to grid';

  @override
  String get actionCutTooltip => 'Cut';

  @override
  String get actionCopyTooltip => 'Copy';

  @override
  String get actionPasteTooltip => 'Paste';

  @override
  String get menuDuplicate => 'Duplicate';

  @override
  String get menuDelete => 'Delete';

  @override
  String get tabDataSource => 'Data Source';

  @override
  String get tabOutline => 'Outline';

  @override
  String get tabProperties => 'Properties';

  @override
  String get dataSourceEmpty => 'No data source attached.';

  @override
  String get dataSourceSelect => 'Select data source';

  @override
  String get toolboxTextEntry => 'Text';

  @override
  String get toolboxShapeEntry => 'Shape';

  @override
  String get toolboxTableEntry => 'Table';

  @override
  String get toolboxImageEntry => 'Image';

  @override
  String get toolboxChartEntry => 'Chart';

  @override
  String get toolboxBarcodeEntry => 'Barcode';

  @override
  String get surfaceEmptyHint =>
      'Drag elements from the toolbox onto the page to begin.';

  @override
  String get bandTypeTitle => 'Report Header';

  @override
  String get bandTypePageHeader => 'Page Header';

  @override
  String get bandTypeColumnHeader => 'Column Header';

  @override
  String get bandTypeGroupHeader => 'Group Header';

  @override
  String get bandTypeDetail => 'Detail';

  @override
  String get bandTypeGroupFooter => 'Group Footer';

  @override
  String get bandTypeColumnFooter => 'Column Footer';

  @override
  String get bandTypePageFooter => 'Page Footer';

  @override
  String get bandTypeSummary => 'Report Footer';

  @override
  String get bandTypeBackground => 'Background';

  @override
  String get bandTypeNoData => 'No Data';

  @override
  String get expandToolboxTooltip => 'Expand toolbox';

  @override
  String get collapseToolboxTooltip => 'Collapse toolbox';

  @override
  String get expandPanelTooltip => 'Expand panel';

  @override
  String get collapsePanelTooltip => 'Collapse panel';

  @override
  String get actionArrangeTooltip => 'Arrange';

  @override
  String get arrangeAlignLeft => 'Align left';

  @override
  String get arrangeAlignCenter => 'Align center';

  @override
  String get arrangeAlignRight => 'Align right';

  @override
  String get arrangeAlignTop => 'Align top';

  @override
  String get arrangeAlignMiddle => 'Align middle';

  @override
  String get arrangeAlignBottom => 'Align bottom';

  @override
  String get arrangeDistributeHorizontally => 'Distribute horizontally';

  @override
  String get arrangeDistributeVertically => 'Distribute vertically';

  @override
  String get arrangeBringToFront => 'Bring to front';

  @override
  String get arrangeBringForward => 'Bring forward';

  @override
  String get arrangeSendBackward => 'Send backward';

  @override
  String get arrangeSendToBack => 'Send to back';

  @override
  String get propertiesPosition => 'Position';

  @override
  String get propertiesSize => 'Size';

  @override
  String get propertiesText => 'Text';

  @override
  String get propertiesValue => 'Value';

  @override
  String get valueFieldHint => '[field] or text';

  @override
  String get valueFieldPickerTooltip => 'Insert a data field';

  @override
  String get fieldPickerSearchHint => 'Search fields';

  @override
  String get fieldPickerNoMatches => 'No matching fields';

  @override
  String get valueFieldFxTooltip => 'Build an expression';

  @override
  String get exprEditorTitle => 'Expression';

  @override
  String get exprEditorFieldsLabel => 'Fields';

  @override
  String get exprEditorFunctionsLabel => 'Functions';

  @override
  String get exprEditorSearchHint => 'Search fields and functions';

  @override
  String get exprEditorNoMatches => 'Nothing matches';

  @override
  String get exprFnUpper => 'The text in capital letters';

  @override
  String get exprFnLower => 'The text in small letters';

  @override
  String get exprFnTrim => 'The text without spaces at either end';

  @override
  String get exprFnLength => 'How many characters the text has';

  @override
  String get exprFnConcat => 'The values joined into one text';

  @override
  String get exprFnSubstring => 'Part of a text; the first character is at 0';

  @override
  String get exprFnFormat =>
      'A number or date written in a pattern, as “#,##0.00”';

  @override
  String get exprFnReplace => 'The text with every “from” changed to “to”';

  @override
  String get exprFnPadLeft => 'Filled on the left up to a width, as 000042';

  @override
  String get exprFnPadRight => 'Filled on the right up to a width';

  @override
  String get exprFnWords => 'A whole number in words';

  @override
  String get exprFnMoneyWords =>
      'An amount in words, with its currency, as “EUR”';

  @override
  String get exprFnRoman => 'A whole number as a Roman numeral, as XIV';

  @override
  String get exprFnAbs => 'The number without its sign';

  @override
  String get exprFnRound => 'Rounded to a number of decimal places';

  @override
  String get exprFnCeil => 'Rounded up to a whole number';

  @override
  String get exprFnFloor => 'Rounded down to a whole number';

  @override
  String get exprFnMin => 'The smallest of the numbers';

  @override
  String get exprFnMax => 'The largest of the numbers';

  @override
  String get exprFnIf => 'One of two values, by a condition';

  @override
  String get exprFnCoalesce => 'The first value that is not empty';

  @override
  String get exprFnIsNull => 'Whether the value is missing';

  @override
  String get exprFnIif => 'The value after the first condition that is true';

  @override
  String get exprFnInRange =>
      'Whether a value is at least “from” and below “to”';

  @override
  String get exprFnContains => 'Whether the text has the part in it';

  @override
  String get exprFnStartsWith => 'Whether the text begins with the part';

  @override
  String get exprFnEndsWith => 'Whether the text ends with the part';

  @override
  String get exprFnAddDays => 'The date a number of days later, as a due date';

  @override
  String get exprFnAddMonths => 'The date a number of months later';

  @override
  String get exprFnAddYears => 'The date a number of years later';

  @override
  String get exprFnGetDay => 'The day of the month, 1 to 31';

  @override
  String get exprFnGetMonth => 'The month of the date, 1 to 12';

  @override
  String get exprFnGetYear => 'The year of the date';

  @override
  String get exprFnDateDiffDay => 'How many days lie between two dates';

  @override
  String get exprFnDateDiffMonth =>
      'How many month changes lie between two dates';

  @override
  String get exprFnSum => 'The total over the rows';

  @override
  String get exprFnAvg => 'The average over the rows';

  @override
  String get exprFnCount => 'How many rows have a value';

  @override
  String get exprFnMinOfRows => 'The smallest value in the rows';

  @override
  String get exprFnMaxOfRows => 'The largest value in the rows';

  @override
  String get exprFnCarried => 'The total up to the end of this page';

  @override
  String get exprFnBrought => 'The total before this page';

  @override
  String get exprGroupString => 'String';

  @override
  String get exprGroupMath => 'Math';

  @override
  String get exprGroupLogic => 'Logic';

  @override
  String get exprGroupDate => 'Date';

  @override
  String get exprGroupAggregate => 'Aggregate';

  @override
  String get exprGroupPage => 'Page';

  @override
  String get exprGroupHost => 'Application';

  @override
  String get exprStatusValid => 'Valid';

  @override
  String get exprStatusSyntaxError => 'Incomplete or invalid expression';

  @override
  String exprStatusUnresolved(String name) {
    return 'Field not in the data source: $name';
  }

  @override
  String exprStatusUnknownFunction(String name) {
    return 'Unknown function: $name';
  }

  @override
  String get exprEditorCancel => 'Cancel';

  @override
  String get exprEditorInsert => 'Insert';

  @override
  String get propertiesFormat => 'Format';

  @override
  String get formatHint => 'e.g. #,##0.00';

  @override
  String get formatPresetPickerTooltip => 'Choose a format preset';

  @override
  String get formatPresetNone => 'None';

  @override
  String get formatPresetInteger => 'Integer';

  @override
  String get formatPresetDecimal => 'Decimal';

  @override
  String get formatPresetCurrency => 'Currency';

  @override
  String get formatPresetPercent => 'Percent';

  @override
  String get formatPresetDate => 'Date';

  @override
  String get formatPresetDateTime => 'Date & time';

  @override
  String get errorUnresolvedToken => '#ERROR';

  @override
  String get propertiesBinding => 'Binding';

  @override
  String get propertiesGroup => 'Group';

  @override
  String get propertiesGroupName => 'Group name';

  @override
  String get propertiesGroupNewPage => 'Start on new page';

  @override
  String get propertiesGroupKey => 'Group key';

  @override
  String get propertiesGroupKeepTogether => 'Keep together';

  @override
  String get propertiesGroupReprintHeader => 'Reprint header on each page';

  @override
  String get propertiesGroupOnHeaderHint =>
      'Edit page & group settings on the group header band.';

  @override
  String get propertiesGroupOnFooterHint =>
      'Edit page & group settings on the group footer band.';

  @override
  String get propertiesScope => 'Scope';

  @override
  String get outlineMoveUp => 'Move up';

  @override
  String get outlineMoveDown => 'Move down';

  @override
  String get outlineRemove => 'Remove band';

  @override
  String get outlineRetype => 'Change band type';

  @override
  String get outlineAddBand => 'Add band';

  @override
  String get outlineAddList => 'Add list';

  @override
  String get outlineAddGroup => 'Add group';

  @override
  String get outlineAddHeader => 'Add header';

  @override
  String get outlineAddFooter => 'Add footer';

  @override
  String get outlineAddListFooter => 'Add list footer';

  @override
  String get bandListFooter => 'List Footer';

  @override
  String get bindingExpressionHint => 'Field or expression';

  @override
  String get bindingImageFieldHint => 'Field name';

  @override
  String get bindingClearTooltip => 'Clear binding';

  @override
  String get bindingCollectionHint => 'Collection field';

  @override
  String get bindingFieldPickerTooltip => 'Select a field';

  @override
  String get bindingUnresolved => 'Field not found in the data source';

  @override
  String get propertiesHeight => 'Height';

  @override
  String get propertiesPage => 'Page';

  @override
  String get propertiesMargins => 'Margins';

  @override
  String get propertiesPaper => 'Paper';

  @override
  String get propertiesCustom => 'Custom';

  @override
  String get propertiesWidth => 'Width';

  @override
  String get paperPickerTooltip => 'Choose a paper size';

  @override
  String get orientationPortrait => 'Portrait';

  @override
  String get orientationLandscape => 'Landscape';

  @override
  String paperRoll(int width) {
    return 'Roll $width mm';
  }

  @override
  String get pageContinuous => 'Continuous (roll) page';

  @override
  String get marginPresetNormal => 'Normal';

  @override
  String get marginPresetNarrow => 'Narrow';

  @override
  String get marginPresetWide => 'Wide';

  @override
  String get marginPresetNone => 'None';

  @override
  String get marginPickerTooltip => 'Choose margins';

  @override
  String get propertiesMarginLeft => 'Left';

  @override
  String get propertiesMarginTop => 'Top';

  @override
  String get propertiesMarginRight => 'Right';

  @override
  String get propertiesMarginBottom => 'Bottom';

  @override
  String get reportLabel => 'Report';

  @override
  String get propertiesName => 'Name';

  @override
  String get reportNameHint => 'Report name';

  @override
  String get propertiesEmptyHint => 'Select an object to edit its properties.';

  @override
  String propertiesMultiSelected(int count) {
    return '$count elements selected';
  }

  @override
  String get elementTypeText => 'Text';

  @override
  String get elementTypeShape => 'Shape';

  @override
  String get elementTypeImage => 'Image';

  @override
  String get elementTypeBarcode => 'Barcode';

  @override
  String get elementTypeGeneric => 'Element';

  @override
  String elementSemanticLabel(String type, String id) {
    return '$type element $id';
  }

  @override
  String get resizeHandleTopLeft => 'Resize top-left corner';

  @override
  String get resizeHandleTop => 'Resize top edge';

  @override
  String get resizeHandleTopRight => 'Resize top-right corner';

  @override
  String get resizeHandleRight => 'Resize right edge';

  @override
  String get resizeHandleBottomRight => 'Resize bottom-right corner';

  @override
  String get resizeHandleBottom => 'Resize bottom edge';

  @override
  String get resizeHandleBottomLeft => 'Resize bottom-left corner';

  @override
  String get resizeHandleLeft => 'Resize left edge';

  @override
  String get resizeBandHandle => 'Resize band height';

  @override
  String get canvasMultiSelect => 'Select multiple';

  @override
  String get previewBack => 'Back';

  @override
  String get previewPreviousPage => 'Previous page';

  @override
  String get previewNextPage => 'Next page';

  @override
  String previewPageIndicator(int current, int total) {
    return 'Page $current of $total';
  }

  @override
  String get previewFirstPage => 'First page';

  @override
  String get previewLastPage => 'Last page';

  @override
  String get previewGoToPage => 'Go to page';

  @override
  String get previewFitToWidth => 'Fit to width';

  @override
  String get previewExport => 'Export as PDF';

  @override
  String get previewPrint => 'Print';

  @override
  String get previewShowThumbnails => 'Show page thumbnails';

  @override
  String get previewHideThumbnails => 'Hide page thumbnails';

  @override
  String get modeDesigner => 'Designer';

  @override
  String get modePreview => 'Preview';

  @override
  String get actionRenameTooltip => 'Rename report';

  @override
  String get renameFieldLabel => 'Report name';

  @override
  String get propertiesShape => 'Shape';

  @override
  String get shapeFormLine => 'Line';

  @override
  String get shapeFormRectangle => 'Rectangle';

  @override
  String get shapeFormEllipse => 'Ellipse';

  @override
  String get shapeFormTriangle => 'Triangle';

  @override
  String get shapeFormDiamond => 'Diamond';

  @override
  String get shapeFormPentagon => 'Pentagon';

  @override
  String get shapeFormHexagon => 'Hexagon';

  @override
  String get shapeFormStar => 'Star';

  @override
  String get shapeFormArrowRight => 'Arrow right';

  @override
  String get shapeFormArrowLeft => 'Arrow left';

  @override
  String get shapeFormArrowUp => 'Arrow up';

  @override
  String get shapeFormArrowDown => 'Arrow down';

  @override
  String get shapeFormArrowDouble => 'Double arrow';

  @override
  String get shapeFormChevron => 'Chevron';

  @override
  String get shapeFormRoundRect => 'Rounded rectangle';

  @override
  String get propertiesFont => 'Font';

  @override
  String get fontFamilyLabel => 'Family';

  @override
  String get fontFamilyPickerTooltip => 'Choose font family';

  @override
  String get fontFamilyDefault => 'Default';

  @override
  String fontFamilyUnavailable(String family) {
    return '$family (unavailable)';
  }

  @override
  String get fontSizeLabel => 'Size';

  @override
  String get fontBoldTooltip => 'Bold';

  @override
  String get fontItalicTooltip => 'Italic';

  @override
  String get fontUnderlineTooltip => 'Underline';

  @override
  String get alignLeftTooltip => 'Align left';

  @override
  String get alignCenterTooltip => 'Align center';

  @override
  String get alignRightTooltip => 'Align right';

  @override
  String get alignJustifyTooltip => 'Justify';

  @override
  String get propertiesColor => 'Color';

  @override
  String get colorPickerTooltip => 'Choose color';

  @override
  String get colorHexLabel => 'Hex';

  @override
  String get colorNone => 'None';

  @override
  String get swatchBlack => 'Black';

  @override
  String get swatchWhite => 'White';

  @override
  String get swatchGray => 'Gray';

  @override
  String get swatchSilver => 'Silver';

  @override
  String get swatchRed => 'Red';

  @override
  String get swatchOrange => 'Orange';

  @override
  String get swatchAmber => 'Amber';

  @override
  String get swatchYellow => 'Yellow';

  @override
  String get swatchGreen => 'Green';

  @override
  String get swatchEmerald => 'Emerald';

  @override
  String get swatchTeal => 'Teal';

  @override
  String get swatchCyan => 'Cyan';

  @override
  String get swatchBlue => 'Blue';

  @override
  String get swatchIndigo => 'Indigo';

  @override
  String get swatchViolet => 'Violet';

  @override
  String get swatchPink => 'Pink';

  @override
  String get propertiesAppearance => 'Appearance';

  @override
  String get propertiesFill => 'Fill';

  @override
  String get propertiesOutline => 'Outline';

  @override
  String get propertiesOutlineWidth => 'Width';

  @override
  String get propertiesList => 'List';

  @override
  String get propertiesListRootSource => 'Main dataset (root)';

  @override
  String get bindingCollectionMissing =>
      'List is not bound to a collection field';

  @override
  String get dataSourceAddList => 'Add as list';

  @override
  String get dataSourceAddGroup => 'Add as group';

  @override
  String outlineListLabel(String field) {
    return 'List: $field';
  }

  @override
  String get outlineListUnbound => 'List (unbound)';

  @override
  String get crosstabLabel => 'Crosstab';

  @override
  String get outlineAddCrosstab => 'Add crosstab';

  @override
  String get crosstabScopeRows => '(rows of this scope)';

  @override
  String get crosstabMoveUpHint =>
      'Move up — above the first band a crosstab prints once, before the rows';

  @override
  String get crosstabMoveDownHint =>
      'Move down — below the bands a crosstab prints once, after the rows';

  @override
  String get crosstabRowGroups => 'Row groups';

  @override
  String get crosstabColumnGroups => 'Column groups';

  @override
  String get crosstabMeasures => 'Measures';

  @override
  String get crosstabLayout => 'Layout';

  @override
  String get crosstabAddLevel => 'Add level';

  @override
  String get crosstabAddMeasure => 'Add measure';

  @override
  String get crosstabSort => 'Sort';

  @override
  String get crosstabSortAscending => 'Ascending';

  @override
  String get crosstabSortDescending => 'Descending';

  @override
  String get crosstabSortDataOrder => 'Data order';

  @override
  String get crosstabShowTotal => 'Show total';

  @override
  String get crosstabTotalLabel => 'Total label';

  @override
  String get crosstabAggregate => 'Aggregate';

  @override
  String get crosstabRowLabelWidth => 'Row label width';

  @override
  String get crosstabRowLabelIndent => 'Row label indent';

  @override
  String get crosstabMeasureColumnWidth => 'Measure column width';

  @override
  String get crosstabRowHeight => 'Row height';

  @override
  String get crosstabHeaderRowHeight => 'Header row height';

  @override
  String get crosstabTooWide => 'Wider than the page body';

  @override
  String get crosstabStyleHeader => 'Header cells';

  @override
  String get crosstabStyleCells => 'Data cells';

  @override
  String get crosstabStyleTotals => 'Total cells';

  @override
  String get crosstabStyleReset => 'Reset to default';

  @override
  String get crosstabStyleInherited => 'Inherited';

  @override
  String get crosstabMeasureStyle => 'Cell override';

  @override
  String get exprEditorDeeperFieldHint =>
      'Descendant field — valid inside an aggregate like SUM(…)';

  @override
  String get propertiesColumnLayout => 'Column Layout';

  @override
  String get propertiesColumnLayoutAdd => 'Add column layout';

  @override
  String get propertiesColumnLayoutAddDisabled =>
      'Requires a single detail band with no title, summary, groups, or footer.';

  @override
  String get propertiesColumnLayoutRemove => 'Remove column layout';

  @override
  String get propertiesColumnCount => 'Columns';

  @override
  String get propertiesColumnWidth => 'Column width';

  @override
  String get propertiesColumnSpacing => 'Column spacing';

  @override
  String get propertiesRowSpacing => 'Row spacing';

  @override
  String get propertiesColumnLayoutInactive =>
      'Column layout is inactive: the report isn\'t a single detail band.';

  @override
  String get propertiesColumnErrTooFew => 'Add at least one column.';

  @override
  String get propertiesColumnErrDimensions =>
      'Column width must be greater than zero, and spacing can\'t be negative.';

  @override
  String get propertiesColumnErrGridTooWide =>
      'The columns don\'t fit the page width — reduce the column count or width.';

  @override
  String get propertiesColumnErrLabelTooTall =>
      'The label is taller than the page — reduce the band height so a row fits.';

  @override
  String propertiesColumnElementsClipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elements extend past the column and will be clipped.',
      one: '1 element extends past the column and will be clipped.',
    );
    return '$_temp0';
  }

  @override
  String get propertiesBarcode => 'Barcode';

  @override
  String get propertiesSymbology => 'Symbology';

  @override
  String get barcodeSymbologyAuto => 'Auto';

  @override
  String get propertiesBarcodeData => 'Data';

  @override
  String get barcodeDataLiteral => 'Literal';

  @override
  String get barcodeDataField => 'Field';

  @override
  String get barcodeShowText => 'Show text';

  @override
  String get barcodeQuietZone => 'Quiet zone';

  @override
  String get barcodeEccLevel => 'Error correction';

  @override
  String get barcodeInvalidValue => 'Value is not valid for this symbology';

  @override
  String barcodeAutoInferred(String symbology) {
    return 'Auto → $symbology';
  }

  @override
  String get elementTypeChart => 'Chart';

  @override
  String get propertiesChart => 'Chart';

  @override
  String get propertiesChartType => 'Type';

  @override
  String get chartTypeBar => 'Bar';

  @override
  String get chartTypeLine => 'Line';

  @override
  String get chartTypePie => 'Pie';

  @override
  String get propertiesChartCollection => 'Collection';

  @override
  String get propertiesChartValue => 'Value';

  @override
  String get propertiesChartCategory => 'Category';

  @override
  String get propertiesChartTitle => 'Title';

  @override
  String get propertiesChartShowAxes => 'Show axes';

  @override
  String get propertiesChartShowValueLabels => 'Value labels';

  @override
  String get propertiesChartShowLegend => 'Legend';

  @override
  String get propertiesChartColor => 'Color';

  @override
  String get propertiesVisible => 'Visible';

  @override
  String get propertiesVisibleWhen => 'Visible when';

  @override
  String get propertiesVisibleClear => 'Clear visibility expression';

  @override
  String get propertiesPrintable => 'Print this element';

  @override
  String get propertiesWatermark => 'Watermark';

  @override
  String get watermarkEnable => 'Enable';

  @override
  String get watermarkText => 'Text';

  @override
  String get watermarkColor => 'Color';

  @override
  String get watermarkFontSize => 'Font size';

  @override
  String get watermarkOpacity => 'Opacity';

  @override
  String get watermarkAngle => 'Angle';

  @override
  String get watermarkDefaultText => 'DRAFT';

  @override
  String get watermarkImageExternal =>
      'Image watermark (set outside the designer)';
}
