import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

class PolyBoardPieceInfo {
  final String rawName;
  final String arabicTitle;
  final String explanation;
  final String equation;
  final String installSteps;
  final String material;
  final String codes;
  final bool edgeL1;
  final bool edgeL2;
  final bool edgeW1;
  final bool edgeW2;
  double width;
  double height;
  int count;

  PolyBoardPieceInfo({
    required this.rawName,
    required this.arabicTitle,
    required this.explanation,
    required this.equation,
    required this.installSteps,
    required this.material,
    required this.codes,
    this.edgeL1 = false,
    this.edgeL2 = false,
    this.edgeW1 = false,
    this.edgeW2 = false,
    required this.width,
    required this.height,
    required this.count,
  });

  int get activeEdgesCount =>
      (edgeL1 ? 1 : 0) + (edgeL2 ? 1 : 0) + (edgeW1 ? 1 : 0) + (edgeW2 ? 1 : 0);
}

class _CabinetMeta {
  final bool hasDoubleDoor;
  final bool hasSeparators;
  final bool hasLateralBack;
  final List<String> detectedMaterials;
  final List<String> detectedEdges;

  const _CabinetMeta({
    this.hasDoubleDoor = false,
    this.hasSeparators = false,
    this.hasLateralBack = false,
    this.detectedMaterials = const [],
    this.detectedEdges = const [],
  });
}

class PolyBoardParser {
  static _CabinetMeta _extractCabinetMeta(Uint8List? cabinetBytes) {
    if (cabinetBytes == null || cabinetBytes.isEmpty) {
      return const _CabinetMeta();
    }

    final utf8Text = utf8.decode(cabinetBytes, allowMalformed: true);
    final StringBuffer utf16Buf = StringBuffer();
    for (int i = 0; i + 1 < cabinetBytes.length; i += 2) {
      final codeUnit = cabinetBytes[i] | (cabinetBytes[i + 1] << 8);
      if (codeUnit >= 32 && codeUnit < 0xFFFE) {
        utf16Buf.writeCharCode(codeUnit);
      } else {
        utf16Buf.write(' ');
      }
    }

    final combined = '$utf8Text ${utf16Buf.toString()}';
    final lower = combined.toLowerCase();

    final materials = <String>[];
    for (final m in ['mdf', 'hpl', 'mela_bl', 'chene']) {
      if (lower.contains(m) && !materials.contains(m.toUpperCase())) {
        materials.add(m.toUpperCase());
      }
    }

    final edges = <String>[];
    if (lower.contains('jaune') || combined.contains('Jaune')) {
      edges.add('Jaune');
    }

    return _CabinetMeta(
      hasDoubleDoor: combined.contains('CStructurePorteDouble'),
      hasSeparators: combined.contains('CDataSeparateur'),
      hasLateralBack: lower.contains('lateral back'),
      detectedMaterials: materials,
      detectedEdges: edges,
    );
  }

  static String _arabicLabel(String rawName, _CabinetMeta meta) {
    final s = rawName.toLowerCase();
    if (s.contains('top')) return 'سقف علوي (Top)';
    if (s.contains('bottom')) return 'قاعدة سفلية (Bottom)';
    if (s.contains('left') || s.contains('right') || s.contains('side')) {
      return 'الأجناب (Left / Right Side)';
    }
    if (s.contains('back')) return 'ظهر الوحدة (Back)';
    if (s.contains('shelve') || s.contains('shelf')) {
      return 'أرفف ثابتة/داخلية (Shelves)';
    }
    if (s.contains('division') || s.contains('divider')) {
      return 'قواطيع رأسية (Vertical Divisions)';
    }
    if (s.contains('door')) {
      return meta.hasDoubleDoor || s.contains('double')
          ? 'ضلفة مزدوجة (Double Door)'
          : 'ضلفة واجهة (Door)';
    }
    if (s.contains('drawer')) return 'درج (Drawer)';
    return rawName;
  }

  static String _describePiece(String rawName) {
    final s = rawName.toLowerCase();
    if (s.contains('top')) {
      return 'سقف الوحدة العلوي — يربط الأجناب ويغلق الكتلة من أعلى.';
    }
    if (s.contains('bottom')) {
      return 'قاعدة الوحدة السفلية — تحمل وزن الأرفف وتربط الأجناب من أسفل.';
    }
    if (s.contains('left') || s.contains('right') || s.contains('side')) {
      return 'جنب رأسي — يحدد الارتفاع والعمق للشاسيه وتُثبّت عليه الأرفف والمفصلات.';
    }
    if (s.contains('back')) {
      return 'ظهر الوحدة — يضبط زاوية التربيع (90°) ويمنع التمايل الجانبي.';
    }
    if (s.contains('shelve') || s.contains('shelf')) {
      return 'رف داخلي — يقسّم المساحة الداخلية أفقياً مع مراعاة الغاطس.';
    }
    if (s.contains('division') || s.contains('divider')) {
      return 'قاطوع رأسي — يقسّم المساحة الداخلية إلى خانات مستقلة مع مراعاة الغاطس والخلوص.';
    }
    if (s.contains('door')) {
      return 'ضلفة واجهة — تغلق الوحدة من الأمام وتُركّب بالمفصلات مع خلوص الفتح والغلق.';
    }
    return 'قطعة معتمدة في قائمة التقطيع.';
  }

  static String _buildEquation({
    required String rawName,
    required double w,
    required double h,
    required int count,
    required double cabinetW,
    required double cabinetH,
    required double cabinetD,
    required double sideH,
    required double boardT,
    double? shelfDepthRef,
    required _CabinetMeta meta,
  }) {
    final s = rawName.toLowerCase();
    final fW = w.toStringAsFixed(2);
    final fH = h.toStringAsFixed(2);
    final cW = cabinetW.toStringAsFixed(1);
    final cH = cabinetH.toStringAsFixed(1);
    final cD = cabinetD.toStringAsFixed(1);

    if (s.contains('top') || s.contains('bottom')) {
      return 'الطول = العرض الكلي ($cW سم) | العرض = العمق الكلي ($cD سم) ← الصافي: $fW × $fH سم.';
    }
    if (s.contains('left') || s.contains('right') || s.contains('side')) {
      final vDeduction = (cabinetH - w).clamp(0.0, 20.0);
      return 'الارتفاع = الارتفاع الكلي ($cH سم) − خصم السقف والقاعدة/الغاطس (${vDeduction.toStringAsFixed(2)} سم) = $fW سم | العمق = $fH سم.';
    }
    if (s.contains('back')) {
      final diffW = (cabinetW - w).toStringAsFixed(2);
      final diffH = (cabinetH - h).toStringAsFixed(2);
      final backMode = meta.hasLateralBack ? ' (ظهر غاطس/مفحار)' : '';
      return 'العرض = $cW − خلوص/فحار ($diffW سم) = $fW سم | الارتفاع = $cH − خلوص/فحار ($diffH سم) = $fH سم$backMode.';
    }
    if (s.contains('division') || s.contains('divider')) {
      final double innerH = sideH > 0 ? sideH : (cabinetH - boardT * 2);
      final double dRef = shelfDepthRef ?? cabinetD;
      final double depthRecess = (cabinetD - h).clamp(0.0, 25.0);

      if ((w - innerH).abs() <= 1.5) {
        return 'قاطوع كامل الارتفاع: الارتفاع الصافي = ${innerH.toStringAsFixed(1)} سم | العمق = $cD − خصم/غاطس ($depthRecess سم) = $fH سم.';
      }

      final int bays = math.max(2, (innerH / math.max(1.0, w)).round());
      final double horizDeduction = (innerH - (w * bays)).clamp(0.0, 25.0);
      final depthNote = (h - dRef).abs() <= 0.5
          ? 'مطابق لعمق الرف/القواطيع ($fH سم، خصم $depthRecess سم)'
          : 'العمق = $cD − خصم/غاطس ($depthRecess سم) = $fH سم';
      return 'الارتفاع = ($cH − خصم الأجناب/الأرفف/الخلوص ${horizDeduction.toStringAsFixed(2)} سم) ÷ $bays = $fW سم | $depthNote.';
    }
    if (s.contains('shelve') || s.contains('shelf')) {
      final double innerW = math.max(0.0, cabinetW - boardT * 2);
      final int cols = (count >= 2 || meta.hasSeparators) ? 2 : 1;
      final double widthDeduction = (innerW - (w * cols)).clamp(0.0, 25.0);
      final double depthDeduction = (cabinetD - h).clamp(0.0, 25.0);
      final widthEq = cols > 1
          ? '(${innerW.toStringAsFixed(1)} − خصم القواطيع/الخلوص ${widthDeduction.toStringAsFixed(2)} سم) ÷ $cols = $fW سم'
          : '${innerW.toStringAsFixed(1)} − خصم/غاطس ${widthDeduction.toStringAsFixed(2)} سم = $fW سم';
      return 'العرض = $widthEq | العمق = $cD − خصم الظهر/الغاطس (${depthDeduction.toStringAsFixed(2)} سم) = $fH سم.';
    }
    if (s.contains('door')) {
      final int leaves = (meta.hasDoubleDoor || s.contains('double') || count >= 2) ? 2 : 1;
      final double leafWRef = cabinetW / leaves;
      final String gapW = (leafWRef - h).toStringAsFixed(2);
      final String gapH = (cabinetH - w).toStringAsFixed(2);
      return 'الارتفاع = الارتفاع الكلي ($cH سم) − خلوص رأسي ($gapH سم) = $fW سم | العرض = (${cW} ÷ $leaves) − خلوص/غاطس ($gapW سم) = $fH سم.';
    }
    return 'المقاس الصافي للتقطيع: $fW × $fH سم.';
  }

  static String _buildInstallNote(String rawName, int edgesCount, _CabinetMeta meta) {
    final s = rawName.toLowerCase();
    final edgeSuffix = meta.detectedEdges.isNotEmpty
        ? ' (${meta.detectedEdges.join(' / ')})'
        : '';
    final edgeInfo = edgesCount > 0
        ? 'مطلوب لصق شريط PVC$edgeSuffix على $edgesCount جوانب.'
        : 'بدون شريط حواف.';

    if (s.contains('top') || s.contains('bottom')) {
      return 'اربط القطعة مع الأجناب بمسامير التجميع واجعل الحافة المقشوطة للأمام. $edgeInfo';
    }
    if (s.contains('left') || s.contains('right') || s.contains('side')) {
      return 'ثبّت الجنبين بين القاعدة والسقف، وعلّم منسوب الأرفف ومراكز المفصلات قبل التقفيل. $edgeInfo';
    }
    if (s.contains('back')) {
      return 'قِس قطرَي الوحدة للتأكد من زاوية 90° ثم ثبّت الظهر في مكانه لربط الشاسيه. $edgeInfo';
    }
    if (s.contains('division') || s.contains('divider')) {
      return 'ثبّت القاطوع رأسياً حسب الخلوص والغاطس المحدد لضمان تساوي الفتحات. $edgeInfo';
    }
    if (s.contains('shelve') || s.contains('shelf')) {
      return 'ركّب الرف أفقياً حسب الغاطس المحدد واجعل الحافة المقشوطة للواجهة الأمامية. $edgeInfo';
    }
    if (s.contains('door')) {
      return 'افتح مكان المفصلات (فحر 35 مم) واضبط خلوص الضلفة بعد التركيب. $edgeInfo';
    }
    return 'راجع اتجاه القطعة والخلوص قبل التثبيت. $edgeInfo';
  }

  static String _detectMaterial(String lineLower, String rawName, _CabinetMeta meta) {
    if (rawName.toLowerCase().contains('back') ||
        lineLower.contains('6 مم') ||
        lineLower.contains('6mm')) {
      return 'أبلكاش مفحار 6 مم';
    }
    if (lineLower.contains('hpl') || meta.detectedMaterials.contains('HPL')) {
      return 'HPL 18 مم';
    }
    return 'MDF 18 مم';
  }

  static List<PolyBoardPieceInfo> parseBytes(
    Uint8List bytes, {
    Uint8List? cabinetBytes,
  }) {
    final utf8Text = utf8.decode(bytes, allowMalformed: true);
    final lowerUtf8 = utf8Text.toLowerCase();

    if (utf8Text.contains(';') &&
        (lowerUtf8.contains('top') ||
            lowerUtf8.contains('side') ||
            lowerUtf8.contains('door') ||
            lowerUtf8.contains('back'))) {
      return parseContent(utf8Text, cabinetBytes: cabinetBytes);
    }

    final StringBuffer utf16Buf = StringBuffer();
    for (int i = 0; i + 1 < bytes.length; i += 2) {
      final codeUnit = bytes[i] | (bytes[i + 1] << 8);
      if (codeUnit >= 32 && codeUnit < 0xFFFE) {
        utf16Buf.writeCharCode(codeUnit);
      } else {
        utf16Buf.write(' ');
      }
    }

    final parsedUtf16 = parseContent(utf16Buf.toString(), cabinetBytes: cabinetBytes);
    if (parsedUtf16.isNotEmpty) return parsedUtf16;

    final latinText = latin1.decode(bytes);
    return parseContent('$utf8Text\n$latinText', cabinetBytes: cabinetBytes);
  }

  static List<PolyBoardPieceInfo> parseContent(
    String rawContent, {
    Uint8List? cabinetBytes,
  }) {
    final meta = _extractCabinetMeta(cabinetBytes);
    final List<Map<String, dynamic>> rawRows = [];

    for (final line in rawContent.split(RegExp(r'[\r\n]+'))) {
      final trimmedLine = line.trim();
      if (trimmedLine.isEmpty) continue;

      if (trimmedLine.contains(';')) {
        final cols = trimmedLine.split(';').map((e) => e.trim()).toList();
        if (cols.length >= 6) {
          final w = double.tryParse(cols[0]);
          final h = double.tryParse(cols[1]);
          final c = int.tryParse(cols[2]);

          if (w != null && h != null && w > 0 && h > 0 && c != null && c > 0) {
            final partName = cols[5];
            if (partName.isNotEmpty) {
              final bool eL1 = cols.length > 13 && cols[13].isNotEmpty;
              final bool eL2 = cols.length > 14 && cols[14].isNotEmpty;
              final bool eW1 = cols.length > 15 && cols[15].isNotEmpty;
              final bool eW2 = cols.length > 16 && cols[16].isNotEmpty;

              rawRows.add({
                'w': w,
                'h': h,
                'c': c,
                'mat': _detectMaterial(cols[3].toLowerCase(), partName, meta),
                'name': partName,
                'eL1': eL1,
                'eL2': eL2,
                'eW1': eW1,
                'eW2': eW2,
              });
            }
          }
        }
      }
    }

    double cabinetW = 80.0;
    double cabinetD = 58.2;
    double sideH = 76.6;
    double? shelfDepthRef;

    for (final r in rawRows) {
      final n = (r['name'] as String).toLowerCase();
      if (n.contains('top') || n.contains('bottom')) {
        cabinetW = r['w'] as double;
        cabinetD = r['h'] as double;
      } else if (n.contains('side')) {
        sideH = r['w'] as double;
      } else if (n.contains('shelve') || n.contains('shelf')) {
        shelfDepthRef = r['h'] as double;
      }
    }

    final double cabinetH =
        (cabinetW - sideH).abs() <= 5.0 ? cabinetW : (sideH + 3.4);
    final double boardT = ((cabinetH - sideH) / 2.0).clamp(1.6, 2.0);

    final List<PolyBoardPieceInfo> items = [];
    for (final r in rawRows) {
      final name = r['name'] as String;
      final w = r['w'] as double;
      final h = r['h'] as double;
      final c = r['c'] as int;
      final eL1 = r['eL1'] as bool;
      final eL2 = r['eL2'] as bool;
      final eW1 = r['eW1'] as bool;
      final eW2 = r['eW2'] as bool;
      final int edgesCount =
          (eL1 ? 1 : 0) + (eL2 ? 1 : 0) + (eW1 ? 1 : 0) + (eW2 ? 1 : 0);

      String codeLabel = 'بدون';
      if (edgesCount == 4) {
        codeLabel = 'شريط 4 جوانب';
      } else if (edgesCount == 3) {
        codeLabel = 'شريط 3 جوانب';
      } else if (edgesCount == 2) {
        codeLabel = 'شريط طول 2';
      } else if (edgesCount == 1) {
        codeLabel = 'شريط طول 1';
      } else if (name.toLowerCase().contains('back')) {
        codeLabel = 'مفحار ظهر';
      }

      items.add(
        PolyBoardPieceInfo(
          rawName: name,
          arabicTitle: _arabicLabel(name, meta),
          explanation: _describePiece(name),
          equation: _buildEquation(
            rawName: name,
            w: w,
            h: h,
            count: c,
            cabinetW: cabinetW,
            cabinetH: cabinetH,
            cabinetD: cabinetD,
            sideH: sideH,
            boardT: boardT,
            shelfDepthRef: shelfDepthRef,
            meta: meta,
          ),
          installSteps: _buildInstallNote(name, edgesCount, meta),
          material: r['mat'] as String,
          codes: codeLabel,
          edgeL1: eL1,
          edgeL2: eL2,
          edgeW1: eW1,
          edgeW2: eW2,
          width: w,
          height: h,
          count: c,
        ),
      );
    }

    final Map<String, PolyBoardPieceInfo> uniqueItems = {};
    for (final item in items) {
      final key =
          '${item.rawName.toLowerCase()}_${item.width}_${item.height}_${item.material}_${item.count}';
      uniqueItems.putIfAbsent(key, () => item);
    }

    return uniqueItems.values.toList();
  }
}