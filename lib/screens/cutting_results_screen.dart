// ignore_for_file: deprecated_member_use

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../engine/nesting_engine.dart';
import '../engine/polyboard_parser.dart';
import '../models/company_profile.dart';
import '../services/export_service.dart';

class CuttingResultsScreen extends StatelessWidget {
  final String projectName;
  final String clientName;
  final NestingResult result;
  final CompanyProfile? companyProfile;
  final String sourceLabel;

  const CuttingResultsScreen({
    super.key,
    required this.projectName,
    required this.clientName,
    required this.result,
    this.companyProfile,
    this.sourceLabel = 'مخطط تقطيع شامل',
  });

  String _explainPieceUsage(String partName) {
    final s = partName.toLowerCase();
    if (s.contains('سقف') || s.contains('top')) {
      return 'سقف الوحدة العلوي — يغلق الكتلة من الأعلى ويربط الأجناب والقواطيع العلوية؛ راجع اتجاه القشاط والربط مع الجنب.';
    }
    if (s.contains('قاعدة') || s.contains('bottom')) {
      return 'قاعدة الوحدة السفلية — تتحمل وزن المحتويات والأرفف وتثبّت الأجناب والقواطيع السفلية بإحكام.';
    }
    if (s.contains('جنب') || s.contains('side') || s.contains('left') || s.contains('right')) {
      return 'جنب رأسي للشاسيه — يحدد الارتفاع والعمق الكلي للوحدة، وتُركّب عليه الأرفف الداخلية ومفصلات الضلفة.';
    }
    if (s.contains('ظهر') || s.contains('back')) {
      return 'ظهر الوحدة — يضبط زاوية التربيع (90°) ويمنع التمايل أو الالتواء؛ تأكد من استقامة الأقطار قبل التثبيت النهائي.';
    }
    if (s.contains('رف') || s.contains('shel')) {
      return 'رف داخلي أفقي — يقسم مساحة التخزين؛ راجع عمق الرف وخلوص الباب/المجرى وحافة القشاط الأمامية.';
    }
    if (s.contains('قاطوع') || s.contains('division') || s.contains('divider')) {
      return 'قاطوع رأسي داخلي — يقسم عرض الوحدة إلى خانات مستقلة لزيادة التحميل وتقسيم الأرفف أو الضلف.';
    }
    if (s.contains('ضلفة') || s.contains('door')) {
      return 'ضلفة واجهة خارجية — راجع خلوص الفتح والغلق (Gap)، واتجاه الثمرة/القشاط على الحواف الأربع، ومواضع المفصلات.';
    }
    if (s.contains('درج') || s.contains('drawer')) {
      return 'جزء درج (وش أو علبة) — راجع خلوص مجرى السكة الجانبية وارتفاع الدرج حتى لا يحتك بالرف أو الضلفة.';
    }
    return PolyBoardParser.parseContent(partName).isNotEmpty
        ? PolyBoardParser.parseContent(partName).first.explanation
        : 'قطعة تقطيع معتمدة ضمن قائمة المشروع — راجع المقاس الصافي، اتجاه الثمرة، وحواف القشاط قبل البدء.';
  }

  String _workshopTipForPiece(dynamic p) {
    final name = (p.partName ?? '').toString().toLowerCase();
    final bool rotated = p.rotated == true;
    final String rotNote = rotated
        ? 'تم تدوير القطعة على اللوح لتقليل الهالك؛ راعِ اتجاه الثمرة أثناء التجميع.'
        : 'موضوعة وفق الاتجاه القياسي للوح.';

    if (name.contains('ضلفة') || name.contains('door')) {
      return '$rotNote يُفضّل كبس/لصق شريط الحواف على الجوانب الأربعة وتنعيم الزوايا قبل تركيب المفصلات.';
    }
    if (name.contains('ظهر') || name.contains('back')) {
      return '$rotNote ثبّت الظهر بعد قياس القطرين المتعامدين للتأكد من أن الوحدة مربّعة 100%.';
    }
    if (name.contains('قاطوع') || name.contains('division') || name.contains('رف') || name.contains('shel')) {
      return '$rotNote علّم أماكن التثبيت بدقة على الأجناب والقاعدة/السقف قبل الربط النهائي.';
    }
    return '$rotNote تحقق من المقاس بالمتر أو القدم قبل القص وتجنب خدش الوجه الظاهر.';
  }

  String _formatEdges(dynamic p) {
    final edges = <String>[
      if (p.edgeL1 == true) 'طول 1',
      if (p.edgeL2 == true) 'طول 2',
      if (p.edgeW1 == true) 'عرض 1',
      if (p.edgeW2 == true) 'عرض 2',
    ];
    if (edges.isNotEmpty) {
      return 'شريط PVC: ${edges.join(' • ')}';
    }
    final name = (p.partName ?? '').toString().toLowerCase();
    if (name.contains('ضلفة') || name.contains('door')) {
      return 'شريط PVC: 4 جوانب (موصى به للواجهة)';
    }
    if (name.contains('رف') || name.contains('shel') || name.contains('سقف') || name.contains('top') || name.contains('قاعدة') || name.contains('bottom')) {
      return 'شريط PVC: حافة أمامية/طولية حسب التشطيب';
    }
    return 'بدون شريط حواف محدد';
  }

  double _pieceEdgeMeters(dynamic p) {
    final double l = ((p.placedLength ?? 0) as num).toDouble() / 100.0;
    final double w = ((p.placedWidth ?? 0) as num).toDouble() / 100.0;
    double meters = 0.0;
    if (p.edgeL1 == true) meters += l;
    if (p.edgeL2 == true) meters += l;
    if (p.edgeW1 == true) meters += w;
    if (p.edgeW2 == true) meters += w;
    if (meters > 0) return meters;

    final name = (p.partName ?? '').toString().toLowerCase();
    if (name.contains('ضلفة') || name.contains('door')) {
      return (l + w) * 2;
    }
    if (name.contains('رف') || name.contains('shel')) {
      return l;
    }
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final materials = result.sheetsByMaterial.keys.toList();
    final company = companyProfile ?? CompanyProfile();

    double computedTotalEdgeMeters = result.totalEdgeMeters;
    if (computedTotalEdgeMeters <= 0) {
      for (final sheets in result.sheetsByMaterial.values) {
        for (final sh in sheets) {
          for (final p in sh.placedPieces) {
            computedTotalEdgeMeters += _pieceEdgeMeters(p);
          }
        }
      }
    }

    return DefaultTabController(
      length: math.max(1, materials.length),
      child: Scaffold(
        appBar: AppBar(
          title: Text("${company.name} — $projectName"),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: ElevatedButton.icon(
                onPressed: () async {
                  final path = await ExportService.exportToDxf(
                    projectName: "${company.name}_$projectName",
                    result: result,
                  );
                  if (path != null && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text("تم حفظ ملف CNC (DXF) في: $path"),
                        backgroundColor: const Color(0xFF0D9488),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.precision_manufacturing,
                    color: Colors.black, size: 18),
                label: const Text(
                  "تصدير DXF للـ CNC",
                  style: TextStyle(
                      color: Colors.black, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amberAccent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: ElevatedButton.icon(
                onPressed: () {
                  final clientHeader = [
                    if (clientName.trim().isNotEmpty) "العميل: $clientName",
                    "الشركة: ${company.name}",
                    if (company.phone.trim().isNotEmpty) "هاتف: ${company.phone}",
                    if (company.address.trim().isNotEmpty) "العنوان: ${company.address}",
                  ].join("  |  ");

                  ExportService.exportToPdf(
                    projectName: "${company.name} - $projectName",
                    clientName: clientHeader,
                    result: result,
                  );
                },
                icon: const Icon(Icons.picture_as_pdf,
                    color: Colors.black, size: 18),
                label: const Text(
                  "تصدير PDF للورشة",
                  style: TextStyle(
                      color: Colors.black, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2DD4BF),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
          bottom: materials.isEmpty
              ? null
              : TabBar(
                  isScrollable: true,
                  indicatorColor: const Color(0xFF2DD4BF),
                  labelColor: const Color(0xFF2DD4BF),
                  unselectedLabelColor: Colors.white70,
                  tabs: materials.map((mat) {
                    final count = result.sheetsByMaterial[mat]!.length;
                    return Tab(text: "$mat ($count لوح)");
                  }).toList(),
                ),
        ),
        body: Column(
          children: [
            // ترويسة بيانات الشركة والمشروع
            Container(
              width: double.infinity,
              color: const Color(0xFF161F30),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Wrap(
                spacing: 18,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.business, color: Color(0xFF2DD4BF), size: 18),
                      const SizedBox(width: 8),
                      Text(
                        company.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.white,
                        ),
                      ),
                      if (company.phone.trim().isNotEmpty) ...[
                        const SizedBox(width: 12),
                        Text(
                          "📞 ${company.phone}",
                          style: const TextStyle(fontSize: 12, color: Colors.white70),
                        ),
                      ],
                      if (company.address.trim().isNotEmpty) ...[
                        const SizedBox(width: 12),
                        Text(
                          "📍 ${company.address}",
                          style: const TextStyle(fontSize: 12, color: Colors.white70),
                        ),
                      ],
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF14B8A6).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      "المصدر: $sourceLabel${clientName.trim().isNotEmpty ? ' • العميل: $clientName' : ''}",
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF2DD4BF),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // دليل تنفيذ سريع لمن لا يعرف تفاصيل المشروع أو الوحدة
            Container(
              width: double.infinity,
              color: const Color(0xFF132238),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: const Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  Text(
                    "📌 دليل التنفيذ السريع للورشة:",
                    style: TextStyle(
                      color: Color(0xFF2DD4BF),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    "1) ابدأ بقص ألواح الشاسيه (قاعدة، سقف، أجناب) وراجع الزاوية 90°",
                    style: TextStyle(color: Colors.white70, fontSize: 11.5),
                  ),
                  Text(
                    "2) ثبّت القواطيع والأرفف الداخلية ثم الظهر والضلفة مع مراعاة الخلوص والقشاط",
                    style: TextStyle(color: Colors.white70, fontSize: 11.5),
                  ),
                ],
              ),
            ),

            // شريط الإحصائيات الإجمالية
            Container(
              color: const Color(0xFF0F172A),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _statCard(
                    "إجمالي الألواح",
                    "${result.totalSheetsCount} لوح",
                    Icons.layers_outlined,
                    const Color(0xFF2DD4BF),
                  ),
                  _statCard(
                    "إجمالي شريط الحواف (PVC)",
                    "${computedTotalEdgeMeters.toStringAsFixed(2)} متر",
                    Icons.straighten,
                    Colors.orangeAccent,
                  ),
                  _statCard(
                    "نسبة الهالك الإجمالية",
                    "${result.overallWastePercent.toStringAsFixed(1)}%",
                    Icons.pie_chart_outline,
                    result.overallWastePercent > 25
                        ? Colors.redAccent
                        : Colors.greenAccent,
                  ),
                  _statCard(
                    "عدد الخامات المفصولة",
                    "${materials.length} خامات",
                    Icons.category_outlined,
                    Colors.lightBlueAccent,
                  ),
                ],
              ),
            ),

            if (result.oversizedPieces.isNotEmpty)
              Container(
                width: double.infinity,
                color: Colors.red.withValues(alpha: 0.2),
                padding: const EdgeInsets.all(10),
                child: Text(
                  "تنبيه: يوجد ${result.oversizedPieces.length} قطعة مقاسها أكبر من مقاس اللوح القياسي!",
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.redAccent, fontWeight: FontWeight.bold),
                ),
              ),

            Expanded(
              child: materials.isEmpty
                  ? const Center(child: Text("لا توجد قطع للتقطيع"))
                  : TabBarView(
                      children: materials.map((mat) {
                        final sheets = result.sheetsByMaterial[mat]!;
                        double matEdgeMeters = sheets.fold(
                            0.0, (s, sh) => s + sh.totalEdgeMeters);
                        if (matEdgeMeters <= 0) {
                          for (final sh in sheets) {
                            for (final p in sh.placedPieces) {
                              matEdgeMeters += _pieceEdgeMeters(p);
                            }
                          }
                        }
                        return _MaterialSheetsView(
                          materialName: mat,
                          sheets: sheets,
                          materialEdgeMeters: matEdgeMeters,
                          explainBuilder: _explainPieceUsage,
                          edgeBuilder: _formatEdges,
                          tipBuilder: _workshopTipForPiece,
                          pieceEdgeMetersBuilder: _pieceEdgeMeters,
                        );
                      }).toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color) {
    return Row(
      children: [
        CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(color: Colors.white54, fontSize: 11)),
            Text(value,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.bold, fontSize: 15)),
          ],
        ),
      ],
    );
  }
}

class _MaterialSheetsView extends StatelessWidget {
  final String materialName;
  final List<NestingSheet> sheets;
  final double materialEdgeMeters;
  final String Function(String partName) explainBuilder;
  final String Function(dynamic p) edgeBuilder;
  final String Function(dynamic p) tipBuilder;
  final double Function(dynamic p) pieceEdgeMetersBuilder;

  const _MaterialSheetsView({
    required this.materialName,
    required this.sheets,
    required this.materialEdgeMeters,
    required this.explainBuilder,
    required this.edgeBuilder,
    required this.tipBuilder,
    required this.pieceEdgeMetersBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: sheets.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "خامة: $materialName",
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2DD4BF)),
                ),
                Text(
                  "عدد الألواح: ${sheets.length}  |  شريط الحواف المطلوب لهذه الخامة: ${materialEdgeMeters.toStringAsFixed(2)} متر",
                  style: const TextStyle(
                      fontSize: 13,
                      color: Colors.orangeAccent,
                      fontWeight: FontWeight.bold),
                ),
              ],
            ),
          );
        }

        if (index == sheets.length + 1) {
          return Container(
            margin: const EdgeInsets.only(top: 4, bottom: 20),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF161F30),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF14B8A6).withValues(alpha: 0.4)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "خطوات التجميع النهائية في الورشة (دليل خطوة بخطوة)",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2DD4BF),
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  "1. فرز القطع وتأكيد المقاسات: طابق كل قطعة بالكود والمقاس المكتوب (طول × عرض بالسم) قبل تشغيل المنشار أو الراوتر.",
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
                SizedBox(height: 4),
                Text(
                  "2. تقفيل الشاسيه الرئيسي: اربط القاعدة السفلية والسقف العلوي مع الأجناب، ثم ثبّت القواطيع الرأسية والأرفف الداخلية.",
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
                SizedBox(height: 4),
                Text(
                  "3. ضبط التربيع والظهر: قِس قطرَي الوحدة من الزوايا المتقابلة؛ إذا تساويا فالزاوية 90° صحيحة، ثم ثبّت الظهر.",
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
                SizedBox(height: 4),
                Text(
                  "4. تركيب الواجهة والتشطيب: ركّب الضلفة والمفصلات واضبط الخلوص (Gap) ونظّف بقايا الغراء أو القشاط قبل التسليم.",
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ],
            ),
          );
        }

        final sheet = sheets[index - 1];
        double sheetEdgeMeters = sheet.totalEdgeMeters;
        if (sheetEdgeMeters <= 0) {
          for (final p in sheet.placedPieces) {
            sheetEdgeMeters += pieceEdgeMetersBuilder(p);
          }
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 24),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF161F30),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "لوح رقم #${sheet.sheetNumber} (${sheet.sheetLength.toInt()} × ${sheet.sheetWidth.toInt()} سم) — يحتوي على ${sheet.placedPieces.length} قطعة",
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  Row(
                    children: [
                      _badge(
                          "استغلال ${sheet.utilizationPercent.toStringAsFixed(1)}%",
                          Colors.greenAccent),
                      const SizedBox(width: 8),
                      _badge("هالك ${sheet.wastePercent.toStringAsFixed(1)}%",
                          Colors.redAccent),
                      const SizedBox(width: 8),
                      _badge("قشاط ${sheetEdgeMeters.toStringAsFixed(2)} م",
                          Colors.orangeAccent),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // لوحة رسم اللوح بالقطع
              Container(
                height: 320,
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: CustomPaint(
                  size: const Size(double.infinity, 300),
                  painter: _SheetBoardPainter(sheet: sheet),
                ),
              ),
              const SizedBox(height: 14),

              const Text(
                "تفاصيل وشرح القطع المقصوصة في هذا اللوح:",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2DD4BF),
                ),
              ),
              const SizedBox(height: 8),

              // قائمة مفصلة بالقطع وشرح كل قطعة داخل اللوح
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: sheet.placedPieces.length,
                separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white10),
                itemBuilder: (_, pIdx) {
                  final p = sheet.placedPieces[pIdx];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF14B8A6).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            "${p.id}",
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                              color: Color(0xFF2DD4BF),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "${p.partName} — مقاس: ${p.placedLength.toStringAsFixed(1)} × ${p.placedWidth.toStringAsFixed(1)} سم ${p.rotated ? '(تم تدوير القطعة لتقليل الهالك)' : ''}",
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                "${explainBuilder(p.partName)} | ${edgeBuilder(p)}",
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                tipBuilder(p),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF99F6E4),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style:
            TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _SheetBoardPainter extends CustomPainter {
  final NestingSheet sheet;

  _SheetBoardPainter({required this.sheet});

  static const List<Color> _palette = [
    Color(0xFFCCFBF1),
    Color(0xFFE0F2FE),
    Color(0xFFFEF3C7),
    Color(0xFFF3E8FF),
    Color(0xFFDCFCE7),
    Color(0xFFFFE4E6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final double scaleX = size.width / sheet.sheetLength;
    final double scaleY = size.height / sheet.sheetWidth;
    final double scale = math.min(scaleX, scaleY);

    final double boardW = sheet.sheetLength * scale;
    final double boardH = sheet.sheetWidth * scale;
    final double offsetX = (size.width - boardW) / 2;
    final double offsetY = (size.height - boardH) / 2;

    final boardRect = Rect.fromLTWH(offsetX, offsetY, boardW, boardH);
    canvas.drawRect(boardRect, Paint()..color = const Color(0xFFF1F5F9));
    canvas.drawRect(
      boardRect,
      Paint()
        ..color = const Color(0xFF0F172A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    final edgePaint = Paint()
      ..color = const Color(0xFFEA580C)
      ..strokeWidth = 3.0;

    for (int i = 0; i < sheet.placedPieces.length; i++) {
      final p = sheet.placedPieces[i];
      final rx = offsetX + (p.x * scale);
      final ry = offsetY + (p.y * scale);
      final rw = p.placedLength * scale;
      final rh = p.placedWidth * scale;

      final rect = Rect.fromLTWH(rx, ry, rw, rh);
      canvas.drawRect(
        rect,
        Paint()..color = _palette[i % _palette.length],
      );
      canvas.drawRect(
        rect,
        Paint()
          ..color = const Color(0xFF1E293B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );

      if (!p.rotated) {
        if (p.edgeL1) canvas.drawLine(rect.topLeft, rect.topRight, edgePaint);
        if (p.edgeL2) canvas.drawLine(rect.bottomLeft, rect.bottomRight, edgePaint);
        if (p.edgeW1) canvas.drawLine(rect.topLeft, rect.bottomLeft, edgePaint);
        if (p.edgeW2) canvas.drawLine(rect.topRight, rect.bottomRight, edgePaint);
      } else {
        if (p.edgeL1) canvas.drawLine(rect.topLeft, rect.bottomLeft, edgePaint);
        if (p.edgeL2) canvas.drawLine(rect.topRight, rect.bottomRight, edgePaint);
        if (p.edgeW1) canvas.drawLine(rect.topLeft, rect.topRight, edgePaint);
        if (p.edgeW2) canvas.drawLine(rect.bottomLeft, rect.bottomRight, edgePaint);
      }

      if (rw > 34 && rh > 18) {
        final label =
            "${p.id}\n${p.placedLength.toStringAsFixed(0)}×${p.placedWidth.toStringAsFixed(0)}";
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 9.5,
              fontWeight: FontWeight.bold,
            ),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: rw - 4);

        tp.paint(
          canvas,
          Offset(rx + (rw - tp.width) / 2, ry + (rh - tp.height) / 2),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SheetBoardPainter oldDelegate) => true;
}