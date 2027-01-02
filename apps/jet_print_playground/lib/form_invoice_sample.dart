/// The playground's Turkish invoice for a **pre-printed form** (*matbu form*):
/// the paper already carries the boxes and captions, and the report prints only
/// the values into them — authored entirely through the library's public API
/// (`package:jet_print/jet_print.dart`), the way an external consumer would.
///
/// * The form is the `background` band. Each of its elements has
///   `printable: false`, so the designer and the preview show it, and the PDF
///   and the print job leave it out. Here it is drawn; an app with a scan of its
///   paper puts one `ImageElement` there instead. The page has no margins, so
///   that a place on the page is the same place on the paper.
/// * Everything that must stand at a fixed place below the lines is page
///   furniture: a form has one box for the total, and it does not move up when an
///   invoice is short. `CARRIED(SUM(…))` on an invoice's last page is the
///   invoice's total, because carrying starts over with each invoice.
/// * The `{nusha}` parameter names the copy; the host passes one value per copy
///   in `RenderOptions.copies`.
///
/// Field/label names are illustrative sample data and intentionally not
/// localized; only the designer's own chrome is.
library;

import 'package:jet_print/jet_print.dart';

/// The invoice data structure. Each line stores its amount (`tutar`) and the VAT
/// on it (`kdv`); the due date, every total and the total in words are computed
/// by the report.
const JetDataSchema formInvoiceSchema = JetDataSchema(
  name: 'Fatura',
  fields: <FieldDef>[
    FieldDef('faturaNo', type: JetFieldType.string),
    FieldDef('tarih', type: JetFieldType.dateTime),
    FieldDef('vade', type: JetFieldType.integer, description: 'Vade (gün)'),
    FieldDef('unvan', type: JetFieldType.string, description: 'Alıcı unvanı'),
    FieldDef('adres', type: JetFieldType.string),
    FieldDef('vergiDairesi', type: JetFieldType.string),
    FieldDef('vergiNo', type: JetFieldType.string),
    FieldDef(
      'satirlar',
      type: JetFieldType.collection,
      fields: <FieldDef>[
        FieldDef('aciklama', type: JetFieldType.string),
        FieldDef('miktar', type: JetFieldType.integer),
        FieldDef('birim', type: JetFieldType.string),
        FieldDef('birimFiyat', type: JetFieldType.double),
        FieldDef('oran',
            type: JetFieldType.integer, description: 'KDV oranı (%)'),
        FieldDef('tutar', type: JetFieldType.double, description: 'KDV hariç'),
        FieldDef('kdv', type: JetFieldType.double),
      ],
    ),
  ],
);

/// The heights of the page's parts, from top to bottom. Seventeen lines of
/// [_row] points fit between the customer's box and the page totals.
const double _top = 50;
const double _customer = 190;
const double _row = 20;
const double _pageTotals = 60;
const double _bottom = 200;

/// Where the last two start, measured from the top of the page.
const double _pageTotalsTop = 841.89 - _bottom - _pageTotals;
const double _bottomTop = 841.89 - _bottom;

/// The form's ink, lighter than what the report prints.
const JetColor _ink = JetColor(0xFF9DB4C8);
const JetColor _inkText = JetColor(0xFF5F7F9B);

const String _money = '#,##0.00';

/// The section is the invoice, since each one starts a page.
const BoolProperty _lastPage = BoolProperty(
    expression: r'$V{SECTION_PAGE_NUMBER} == $V{SECTION_PAGE_COUNT}');
const BoolProperty _notLastPage = BoolProperty(
    expression: r'$V{SECTION_PAGE_NUMBER} != $V{SECTION_PAGE_COUNT}');
const BoolProperty _notFirstPage =
    BoolProperty(expression: r'$V{SECTION_PAGE_NUMBER} != "1"');

/// A box of the pre-printed form, in page coordinates.
ShapeElement _box(String id, double x, double y, double width, double height) =>
    ShapeElement(
      id: id,
      bounds: JetRect(x: x, y: y, width: width, height: height),
      kind: ShapeKind.rectangle,
      style: const JetBoxStyle(stroke: _ink, strokeWidth: 0.75),
      printable: false,
    );

/// A caption of the pre-printed form, in page coordinates.
TextElement _caption(String id, double x, double y, double width, String text,
        {JetTextAlign align = JetTextAlign.left, double size = 8}) =>
    TextElement(
      id: id,
      bounds: JetRect(x: x, y: y, width: width, height: size * 1.5),
      text: text,
      style: JetTextStyle(fontSize: size, color: _inkText, align: align),
      printable: false,
    );

/// A printed value, in the coordinates of its band. [name] is what the Outline
/// calls it.
TextElement _value(
  String id,
  String name,
  double x,
  double y,
  double width,
  String expression, {
  String? format,
  double height = 14,
  JetTextAlign align = JetTextAlign.left,
  JetFontWeight weight = JetFontWeight.normal,
  double size = 10,
  BoolProperty visible = const BoolProperty(),
}) =>
    TextElement(
      id: id,
      name: name,
      bounds: JetRect(x: x, y: y, width: width, height: height),
      style: JetTextStyle(fontSize: size, weight: weight, align: align),
      expression: expression,
      format: format,
      visible: visible,
    );

/// The pre-printed form: what the paper already has on it.
Band _form() => Band(
      id: 'form',
      type: BandType.background,
      height: 841.89,
      elements: <ReportElement>[
        // The seller's letterhead, kept neutral.
        _box('fLetterhead', 40, 56, 220, 50),
        _caption('fSeller', 48, 62, 204, 'SATICININ ANTETİ', size: 11),
        _caption('fSellerNote', 48, 82, 204,
            'Unvan, adres, vergi dairesi ve numarası (basılı)'),
        _caption('fTitle', 300, 60, 255, 'FATURA',
            align: JetTextAlign.right, size: 20),
        // The customer, and the invoice's number and dates.
        _box('fCustomer', 40, 118, 300, 88),
        _caption('fCustomerCaption', 46, 121, 200, 'SAYIN'),
        _caption('fTaxOffice', 46, 188, 60, 'Vergi dairesi'),
        _caption('fTaxNo', 206, 188, 44, 'Vergi no'),
        _box('fNumbers', 350, 118, 205, 88),
        _caption('fNo', 356, 127, 52, 'Fatura no'),
        _caption('fDate', 356, 147, 52, 'Tarih'),
        _caption('fTerm', 356, 167, 52, 'Vade'),
        _caption('fDue', 356, 187, 52, 'Son ödeme'),
        // The table of the lines: a head, and columns down to the page totals.
        _box('fTableHead', 40, 216, 515, 20),
        _box('fColDescription', 40, 216, 205, _pageTotalsTop - 216),
        _box('fColQuantity', 245, 216, 95, _pageTotalsTop - 216),
        _box('fColPrice', 340, 216, 80, _pageTotalsTop - 216),
        _box('fColVat', 420, 216, 45, _pageTotalsTop - 216),
        _box('fColAmount', 465, 216, 90, _pageTotalsTop - 216),
        _caption('fhDescription', 46, 220, 193, 'Malın / hizmetin cinsi'),
        _caption('fhQuantity', 248, 220, 89, 'Miktar',
            align: JetTextAlign.center),
        _caption('fhPrice', 343, 220, 74, 'Birim fiyat',
            align: JetTextAlign.center),
        _caption('fhVat', 423, 220, 39, 'KDV %', align: JetTextAlign.center),
        _caption('fhAmount', 468, 220, 84, 'Tutar (TL)',
            align: JetTextAlign.center),
        // Page totals.
        _box('fPageTotals', 300, _pageTotalsTop, 255, _pageTotals),
        _caption('fBrought', 306, _pageTotalsTop + 5, 108,
            'Önceki sayfadan devreden'),
        _caption(
            'fPageTotal', 306, _pageTotalsTop + 24, 108, 'Bu sayfa toplamı'),
        _caption('fCarried', 306, _pageTotalsTop + 43, 108, 'Nakli yekûn'),
        // The invoice's totals, its amount in words, and the signatures.
        _box('fWords', 40, _bottomTop + 10, 250, 70),
        _caption('fWordsCaption', 46, _bottomTop + 13, 200, 'Yazı ile'),
        _box('fTotals', 300, _bottomTop + 10, 255, 70),
        _caption('fNet', 306, _bottomTop + 20, 90, 'KDV matrahı'),
        _caption('fVat', 306, _bottomTop + 41, 90, 'Hesaplanan KDV'),
        _caption('fGrand', 306, _bottomTop + 62, 90, 'ÖDENECEK TUTAR'),
        _box('fDelivered', 40, _bottomTop + 90, 250, 54),
        _caption('fDeliveredCaption', 46, _bottomTop + 93, 200, 'Teslim eden'),
        _box('fReceived', 300, _bottomTop + 90, 255, 54),
        _caption('fReceivedCaption', 306, _bottomTop + 93, 200, 'Teslim alan'),
      ],
    );

/// The invoice authored in the reified band model.
ReportDefinition formInvoiceDefinition() => ReportDefinition(
      name: 'Matbu Fatura',
      // No margins: the bands start at the paper's edge, as the scan does.
      page: PageFormat.a4Portrait.copyWith(margins: const JetEdgeInsets.all(0)),
      parameters: const <ReportParameter>[
        ReportParameter(
            name: 'nusha', type: JetFieldType.string, defaultValue: 'ASIL'),
      ],
      furniture: PageFurniture(
        background: _form(),
        pageHeader: Band(
          id: 'pageHeader',
          type: BandType.pageHeader,
          height: _top,
          elements: <ReportElement>[
            _value('copyLabel', 'Nüsha', 300, 32, 255, r'$P{nusha}',
                align: JetTextAlign.right, weight: JetFontWeight.bold),
          ],
        ),
        // What a page starts from, what it adds, and what it carries on.
        columnFooter: Band(
          id: 'pageTotals',
          type: BandType.columnFooter,
          height: _pageTotals,
          elements: <ReportElement>[
            _value(
                'brought', 'Devreden', 415, 4, 134, r'BROUGHT(SUM($F{tutar}))',
                format: _money,
                align: JetTextAlign.right,
                visible: _notFirstPage),
            _value(
                'pageTotal', 'Sayfa toplamı', 415, 23, 134, r'SUM($F{tutar})',
                format: _money, align: JetTextAlign.right),
            _value('carried', 'Nakli yekûn', 415, 42, 134,
                r'CARRIED(SUM($F{tutar}))',
                format: _money,
                align: JetTextAlign.right,
                visible: _notLastPage),
          ],
        ),
        pageFooter: Band(
          id: 'pageFooter',
          type: BandType.pageFooter,
          height: _bottom,
          elements: <ReportElement>[
            _value('totalWords', 'Yazı ile', 46, 27, 238,
                r'"Yalnız " + MONEYWORDS(CARRIED(SUM($F{tutar} + $F{kdv})), "TRY")',
                height: 44, visible: _lastPage),
            _value('netTotal', 'KDV matrahı', 400, 19, 149,
                r'CARRIED(SUM($F{tutar}))',
                format: _money, align: JetTextAlign.right, visible: _lastPage),
            _value('vatTotal', 'KDV toplamı', 400, 40, 149,
                r'CARRIED(SUM($F{kdv}))',
                format: _money, align: JetTextAlign.right, visible: _lastPage),
            _value('grandTotal', 'Ödenecek tutar', 380, 61, 169,
                r'CARRIED(SUM($F{tutar} + $F{kdv}))',
                format: _money,
                align: JetTextAlign.right,
                weight: JetFontWeight.bold,
                visible: _lastPage),
            _value('pageNumber', 'Sayfa no', 215, 158, 340,
                r'"Sayfa " + $V{SECTION_PAGE_NUMBER} + " / " + $V{SECTION_PAGE_COUNT}',
                align: JetTextAlign.right, size: 9),
          ],
        ),
      ),
      body: ReportBody(
        root: DetailScope(
          id: 'root',
          groups: <GroupLevel>[
            GroupLevel(
              id: 'fatura',
              name: 'Fatura',
              key: r'$F{faturaNo}',
              startNewPage: true,
              // The customer's box is on every sheet of the form.
              reprintHeaderOnEachPage: true,
              header: Band(
                id: 'customer',
                type: BandType.groupHeader,
                height: _customer,
                elements: <ReportElement>[
                  _value('unvan', 'Unvan', 46, 84, 288, r'$F{unvan}',
                      weight: JetFontWeight.bold),
                  _value('adres', 'Adres', 46, 100, 288, r'$F{adres}',
                      height: 30),
                  _value('vergiDairesi', 'Vergi dairesi', 106, 136, 96,
                      r'$F{vergiDairesi}'),
                  _value('vergiNo', 'Vergi no', 250, 136, 86, r'$F{vergiNo}'),
                  _value('faturaNo', 'Fatura no', 410, 75, 139, r'$F{faturaNo}',
                      align: JetTextAlign.right),
                  _value('tarih', 'Tarih', 410, 95, 139, r'$F{tarih}',
                      format: 'dd.MM.yyyy', align: JetTextAlign.right),
                  _value('vade', 'Vade', 410, 115, 139, r'$F{vade} + " gün"',
                      align: JetTextAlign.right),
                  _value('sonOdeme', 'Son ödeme', 410, 135, 139,
                      r'ADDDAYS($F{tarih}, $F{vade})',
                      format: 'dd.MM.yyyy',
                      align: JetTextAlign.right,
                      weight: JetFontWeight.bold),
                ],
              ),
            ),
          ],
          children: <ScopeNode>[
            NestedScope(DetailScope(
              id: 'satirlar',
              collectionField: 'satirlar',
              children: <ScopeNode>[
                BandNode(Band(
                  id: 'satir',
                  type: BandType.detail,
                  height: _row,
                  elements: <ReportElement>[
                    _value('aciklama', 'Açıklama', 46, 4, 195, r'$F{aciklama}'),
                    _value('miktar', 'Miktar', 248, 4, 46, r'$F{miktar}',
                        align: JetTextAlign.right),
                    _value('birim', 'Birim', 298, 4, 39, r'$F{birim}'),
                    _value('birimFiyat', 'Birim fiyat', 343, 4, 71,
                        r'$F{birimFiyat}',
                        format: _money, align: JetTextAlign.right),
                    _value('oran', 'KDV oranı', 423, 4, 39, r'$F{oran}',
                        align: JetTextAlign.center),
                    _value('tutar', 'Tutar', 465, 4, 84, r'$F{tutar}',
                        format: _money, align: JetTextAlign.right),
                  ],
                )),
              ],
            )),
          ],
        ),
      ),
    );
