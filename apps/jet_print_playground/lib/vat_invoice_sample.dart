/// The playground's VAT invoice: an invoice whose **lines are grouped by VAT
/// rate**, each rate with its net total above the lines and its VAT below them —
/// authored entirely through the library's public API
/// (`package:jet_print/jet_print.dart`), the way an external consumer would.
///
/// The rate is a group of the nested `lines` list, not of the report: a
/// `DetailScope` carries `groups` as the root does, and their bands total the
/// run of lines they enclose. The invoice itself is a root group that starts a
/// new page. Nothing but quantity, price and rate is stored.
///
/// Field/label names are illustrative sample data and intentionally not
/// localized; only the designer's own chrome is.
library;

import 'package:jet_print/jet_print.dart';

/// The invoice data structure: master fields plus the nested `lines`, which the
/// data source must deliver ordered by `vatRate`, since a group prints once per
/// run of equal keys.
const JetDataSchema vatInvoiceSchema = JetDataSchema(
  name: 'VAT invoice',
  fields: <FieldDef>[
    FieldDef('invoiceNo', type: JetFieldType.string),
    FieldDef('customerName', type: JetFieldType.string),
    FieldDef(
      'lines',
      type: JetFieldType.collection,
      fields: <FieldDef>[
        FieldDef('description', type: JetFieldType.string),
        FieldDef('vatRate', type: JetFieldType.double),
        FieldDef('quantity', type: JetFieldType.integer),
        FieldDef('unitPrice', type: JetFieldType.double),
      ],
    ),
  ],
);

const JetColor _grey = JetColor(0xFF888888);
const JetTextStyle _bold = JetTextStyle(weight: JetFontWeight.bold);
const JetTextStyle _right = JetTextStyle(align: JetTextAlign.right);
const JetTextStyle _boldRight =
    JetTextStyle(weight: JetFontWeight.bold, align: JetTextAlign.right);

/// What a line costs before VAT, and the VAT on it.
const String _net = r'$F{quantity} * $F{unitPrice}';
const String _vat = r'$F{quantity} * $F{unitPrice} * $F{vatRate}';

/// The invoice authored in the reified band model.
ReportDefinition vatInvoiceDefinition() => const ReportDefinition(
      name: 'VAT Invoice',
      page: PageFormat.a4Portrait,
      furniture: PageFurniture(
        pageFooter: Band(
          id: 'pageFooter',
          type: BandType.pageFooter,
          height: 20,
          elements: <ReportElement>[
            TextElement(
              id: 'pageNumber',
              bounds: JetRect(x: 0, y: 2, width: 538, height: 14),
              text: 'Page',
              style: JetTextStyle(
                  fontSize: 9, color: _grey, align: JetTextAlign.right),
              expression: r'"Page " + $V{SECTION_PAGE_NUMBER} + " of " '
                  r'+ $V{SECTION_PAGE_COUNT}',
            ),
          ],
        ),
      ),
      body: ReportBody(
        root: DetailScope(
          id: 'root',
          groups: <GroupLevel>[
            GroupLevel(
              id: 'invoice',
              name: 'invoice',
              key: r'$F{invoiceNo}',
              startNewPage: true,
              header: Band(
                id: 'invoiceHeader',
                type: BandType.groupHeader,
                height: 72,
                elements: <ReportElement>[
                  TextElement(
                    id: 'invoiceTitle',
                    bounds: JetRect(x: 0, y: 0, width: 300, height: 26),
                    text: 'INVOICE',
                    style:
                        JetTextStyle(fontSize: 20, weight: JetFontWeight.bold),
                  ),
                  TextElement(
                    id: 'invoiceNo',
                    bounds: JetRect(x: 338, y: 6, width: 200, height: 16),
                    text: 'invoiceNo',
                    style: _boldRight,
                    expression: r'$F{invoiceNo}',
                  ),
                  TextElement(
                    id: 'customerName',
                    bounds: JetRect(x: 0, y: 34, width: 400, height: 16),
                    text: 'customerName',
                    expression: r'$F{customerName}',
                  ),
                ],
              ),
            ),
          ],
          children: <ScopeNode>[
            NestedScope(DetailScope(
              id: 'lines',
              collectionField: 'lines',
              groups: <GroupLevel>[
                GroupLevel(
                  id: 'rate',
                  name: 'VAT rate',
                  key: r'$F{vatRate}',
                  keepTogether: true,
                  reprintHeaderOnEachPage: true,
                  header: Band(
                    id: 'rateHeader',
                    type: BandType.groupHeader,
                    height: 24,
                    elements: <ReportElement>[
                      TextElement(
                        id: 'rateTitle',
                        bounds: JetRect(x: 0, y: 4, width: 300, height: 16),
                        text: 'VAT rate',
                        style: _bold,
                        expression:
                            r'"Goods at " + FORMAT($F{vatRate}, "0%") + " VAT"',
                      ),
                      TextElement(
                        id: 'rateNet',
                        bounds: JetRect(x: 438, y: 4, width: 100, height: 16),
                        text: 'net',
                        style: _boldRight,
                        expression: 'SUM($_net)',
                        format: '#,##0.00',
                      ),
                    ],
                  ),
                  footer: Band(
                    id: 'rateFooter',
                    type: BandType.groupFooter,
                    height: 26,
                    elements: <ReportElement>[
                      TextElement(
                        id: 'rateVatLabel',
                        bounds: JetRect(x: 238, y: 2, width: 190, height: 16),
                        text: 'VAT',
                        style: _right,
                        expression: r'"VAT " + FORMAT($F{vatRate}, "0%")',
                      ),
                      TextElement(
                        id: 'rateVat',
                        bounds: JetRect(x: 438, y: 2, width: 100, height: 16),
                        text: 'vat',
                        style: _right,
                        expression: 'SUM($_vat)',
                        format: '#,##0.00',
                      ),
                    ],
                  ),
                ),
              ],
              children: <ScopeNode>[
                BandNode(Band(
                  id: 'lineRow',
                  type: BandType.detail,
                  height: 18,
                  elements: <ReportElement>[
                    TextElement(
                      id: 'description',
                      bounds: JetRect(x: 12, y: 2, width: 288, height: 14),
                      text: 'description',
                      expression: r'$F{description}',
                    ),
                    TextElement(
                      id: 'quantity',
                      bounds: JetRect(x: 308, y: 2, width: 40, height: 14),
                      text: 'quantity',
                      style: _right,
                      expression: r'$F{quantity}',
                    ),
                    TextElement(
                      id: 'unitPrice',
                      bounds: JetRect(x: 356, y: 2, width: 72, height: 14),
                      text: 'unitPrice',
                      style: _right,
                      expression: r'$F{unitPrice}',
                      format: '#,##0.00',
                    ),
                    TextElement(
                      id: 'lineNet',
                      bounds: JetRect(x: 438, y: 2, width: 100, height: 14),
                      text: 'net',
                      style: _right,
                      expression: _net,
                      format: '#,##0.00',
                    ),
                  ],
                )),
              ],
              footer: Band(
                id: 'invoiceTotal',
                type: BandType.groupFooter,
                height: 32,
                elements: <ReportElement>[
                  TextElement(
                    id: 'grossLabel',
                    bounds: JetRect(x: 238, y: 8, width: 190, height: 16),
                    text: 'Amount due',
                    style: _boldRight,
                  ),
                  TextElement(
                    id: 'gross',
                    bounds: JetRect(x: 438, y: 8, width: 100, height: 16),
                    text: 'gross',
                    style: _boldRight,
                    // Two aggregates in one expression, over the whole list.
                    expression: 'SUM($_net) + SUM($_vat)',
                    format: '#,##0.00',
                  ),
                ],
              ),
            )),
          ],
        ),
      ),
    );
