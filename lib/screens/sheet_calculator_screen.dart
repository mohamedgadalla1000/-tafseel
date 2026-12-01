import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import '../engine/nesting_engine.dart';
import '../engine/polyboard_parser.dart';
import '../models/company_profile.dart';
import 'cutting_results_screen.dart';

class _CutRowItem {
  final TextEditingController nameCtrl;
  final TextEditingController widthCtrl;
  final TextEditingController heightCtrl;
  final TextEditingController countCtrl;
  String material;
  String code;
  bool edgeL1;
  bool edgeL2;
  bool edgeW1;
  bool edgeW2;
  String equation;
  String installSteps;

  _CutRowItem({
    String name = '',
    String width = '',
    String height = '',
    String count = '1',
    this.material = 'MDF 18 مم',
    this.code = 'بدون',
    this.edgeL1 = false,
    this.edgeL2 = false,
    this.edgeW1 = false,
    this.edgeW2 = false,
    this.equation = '',
    this.installSteps = '',
  })  : nameCtrl = TextEditingController(text: name),
        widthCtrl = TextEditingController(text: width),
        heightCtrl = TextEditingController(text: height),
        countCtrl = TextEditingController(text: count);

  void dispose() {
    nameCtrl.dispose();
    widthCtrl.dispose();
    heightCtrl.dispose();
    countCtrl.dispose();
  }
}

class SheetCalculatorScreen extends StatefulWidget {
  final String projectName;
  final String clientName;
  final CompanyProfile? companyProfile;

  const SheetCalculatorScreen({
    super.key,
    this.projectName = 'مشروع تقطيع',
    this.clientName = '',
    this.companyProfile,
  });

  @override
  State<SheetCalculatorScreen> createState() => _SheetCalculatorScreenState();
}

class _SheetCalculatorScreenState extends State<SheetCalculatorScreen> {
  static const List<String> _materials = [
    'MDF 18 مم',
    'HPL 18 مم',
    'كونتر ساندوتش 18 مم',
    'أبلكاش مفحار 4 مم',
    'أبلكاش مفحار 6 مم',
    'أكريليك / بولي لاك 18 مم',
  ];

  static const List<String> _codes = [
    'بدون',
    'شريط طول 1',
    'شريط طول 2',
    'شريط 3 جوانب',
    'شريط 4 جوانب',
    'مفحار ظهر',
  ];

  bool _differentSheets = false;
  bool _showEdgeCode = true;
  bool _allowRotation = false;
  String _defaultMaterial = 'MDF 18 مم';

  final TextEditingController _sheetLCtrl = TextEditingController(text: '244');
  final TextEditingController _sheetWCtrl = TextEditingController(text: '122');
  final TextEditingController _kerfCtrl = TextEditingController(text: '0.4');
  final List<_CutRowItem> _rows = [_CutRowItem()];

  @override
  void dispose() {
    _sheetLCtrl.dispose();
    _sheetWCtrl.dispose();
    _kerfCtrl.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  String _normalizeCode(String rawCode) {
    if (_codes.contains(rawCode)) return rawCode;
    final c = rawCode.toLowerCase();
    if (c.contains('4')) return 'شريط 4 جوانب';
    if (c.contains('3')) return 'شريط 3 جوانب';
    if (c.contains('طول 1') || c.contains('l1')) return 'شريط طول 1';
    if (c.contains('طول 2') || c.contains('l2')) return 'شريط طول 2';
    if (c.contains('مفحار') || c.contains('6g1') || c.contains('back')) {
      return 'مفحار ظهر';
    }
    return 'بدون';
  }

  String _normalizeMaterial(String rawMat) {
    if (_materials.contains(rawMat)) return rawMat;
    final m = rawMat.toLowerCase();
    if (m.contains('hpl')) return 'HPL 18 مم';
    if (m.contains('6') || m.contains('back')) return 'أبلكاش مفحار 6 مم';
    if (m.contains('4') || m.contains('أبلكاش')) return 'أبلكاش مفحار 4 مم';
    if (m.contains('كونتر')) return 'كونتر ساندوتش 18 مم';
    if (m.contains('أكريليك') || m.contains('بولي')) {
      return 'أكريليك / بولي لاك 18 مم';
    }
    return 'MDF 18 مم';
  }

  void _syncEdgesFromCode(_CutRowItem r) {
    switch (r.code) {
      case 'شريط طول 1':
        r.edgeL1 = true;
        r.edgeL2 = false;
        r.edgeW1 = false;
        r.edgeW2 = false;
        break;
      case 'شريط طول 2':
        r.edgeL1 = true;
        r.edgeL2 = true;
        r.edgeW1 = false;
        r.edgeW2 = false;
        break;
      case 'شريط 3 جوانب':
        r.edgeL1 = true;
        r.edgeL2 = true;
        r.edgeW1 = true;
        r.edgeW2 = false;
        break;
      case 'شريط 4 جوانب':
        r.edgeL1 = true;
        r.edgeL2 = true;
        r.edgeW1 = true;
        r.edgeW2 = true;
        break;
      default:
        r.edgeL1 = false;
        r.edgeL2 = false;
        r.edgeW1 = false;
        r.edgeW2 = false;
        break;
    }
  }

  void _addRow() {
    setState(() {
      _rows.add(_CutRowItem(material: _defaultMaterial));
    });
  }

  void _removeRow(int index) {
    if (_rows.length == 1) return;
    setState(() {
      _rows[index].dispose();
      _rows.removeAt(index);
    });
  }

  int get _totalPieces {
    int total = 0;
    for (final r in _rows) {
      final w = double.tryParse(r.widthCtrl.text.trim()) ?? 0;
      final h = double.tryParse(r.heightCtrl.text.trim()) ?? 0;
      final c = int.tryParse(r.countCtrl.text.trim()) ?? 0;
      if (w > 0 && h > 0 && c > 0) total += c;
    }
    return total;
  }

  void _openPolyBoardImporter() {
    final inputCtrl = TextEditingController();
    List<PolyBoardPieceInfo> parsedPreview = [];
    Uint8List? cutListBytes;
    Uint8List? cabinetBytes;
    String? cutListFileName;
    String? cabinetFileName;
    String statusMessage =
        'اسحب ملف التقطيع (.txt / .csv) وملف الوحدة الأصلي (.pb-cab / .ocp) معاً أو اخترهما ليتم دمجهما وشرح الغاطس والخلوص تلقائياً.';

    void reparseCombined(StateSetter setDlgState) {
      List<PolyBoardPieceInfo> pieces = [];
      if (cutListBytes != null) {
        pieces = PolyBoardParser.parseBytes(
          cutListBytes!,
          cabinetBytes: cabinetBytes,
        );
      } else if (inputCtrl.text.trim().isNotEmpty) {
        pieces = PolyBoardParser.parseContent(
          inputCtrl.text,
          cabinetBytes: cabinetBytes,
        );
      }

      final parts = <String>[];
      if (cutListFileName != null) {
        parts.add('التقطيع: $cutListFileName');
      }
      if (cabinetFileName != null) {
        parts.add('الوحدة الأصلية: $cabinetFileName');
      }

      setDlgState(() {
        parsedPreview = pieces;
        if (parts.isNotEmpty) {
          statusMessage =
              'تم تحميل (${parts.join(' + ')}) — ${pieces.length} بند جاهز للتحليل.';
        }
      });
    }

    bool isBinaryCabinetFile(String fileName, Uint8List bytes) {
      final lower = fileName.toLowerCase();
      if (lower.endsWith('.pb-cab') ||
          lower.endsWith('.ocp') ||
          lower.endsWith('.pp') ||
          lower.endsWith('.pbx')) {
        return true;
      }
      final header = utf8.decode(bytes.take(64).toList(), allowMalformed: true);
      return header.contains('KPolyBoardCabinet');
    }

    Future<void> loadMultipleFilePaths(
      List<String> rawPaths,
      StateSetter setDlgState, {
      String? forcedRole,
    }) async {
      for (final rawPath in rawPaths) {
        final cleanPath = rawPath.replaceAll('"', '').trim();
        if (cleanPath.isEmpty) continue;
        final file = File(cleanPath);
        if (!await file.exists()) {
          setDlgState(() {
            statusMessage = 'تعذر الوصول للملف: $cleanPath';
          });
          continue;
        }
        final bytes = await file.readAsBytes();
        final fileName = file.uri.pathSegments.last;

        if (forcedRole == 'cabinet' ||
            (forcedRole == null && isBinaryCabinetFile(fileName, bytes))) {
          cabinetBytes = bytes;
          cabinetFileName = fileName;
        } else {
          cutListBytes = bytes;
          cutListFileName = fileName;
        }
      }
      reparseCombined(setDlgState);
    }

    Future<void> pickFilesFromWindows(
      StateSetter setDlgState, {
      String? forcedRole,
    }) async {
      try {
        final filter = forcedRole == 'cabinet'
            ? 'PolyBoard Cabinet (*.pb-cab;*.ocp;*.pp;*.pbx;*.*)|*.*'
            : forcedRole == 'cutlist'
                ? 'Cut List Files (*.txt;*.csv;*.*)|*.*'
                : 'PolyBoard & Cut Files (*.txt;*.csv;*.pb-cab;*.ocp;*.*)|*.*';

        final result = await Process.run(
          'powershell',
          [
            '-NoProfile',
            '-Command',
            '[Console]::OutputEncoding = [System.Text.Encoding]::UTF8; '
                'Add-Type -AssemblyName System.Windows.Forms; '
                '\$dlg = New-Object System.Windows.Forms.OpenFileDialog; '
                '\$dlg.Multiselect = \$true; '
                '\$dlg.Filter = "$filter"; '
                'if (\$dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { '
                '\$joined = (\$dlg.FileNames -join "`n"); '
                '[Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes(\$joined)) }',
          ],
        );
        final b64 = (result.stdout ?? '').toString().trim();
        if (b64.isNotEmpty) {
          final decoded = utf8.decode(base64Decode(b64)).trim();
          final paths = decoded
              .split(RegExp(r'[\r\n]+'))
              .where((e) => e.trim().isNotEmpty)
              .toList();
          if (paths.isNotEmpty) {
            await loadMultipleFilePaths(
              paths,
              setDlgState,
              forcedRole: forcedRole,
            );
          }
        }
      } catch (e) {
        setDlgState(() {
          statusMessage = 'تعذر فتح نافذة اختيار الملفات: $e';
        });
      }
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) {
          return Dialog(
            backgroundColor: const Color(0xFF161F30),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Container(
              width: 780,
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.88),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'سحب وتحليل وشرح ملفات PolyBoard (دمج الملفين)',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Colors.white),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white70),
                        onPressed: () {
                          inputCtrl.dispose();
                          Navigator.pop(ctx);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropTarget(
                    onDragDone: (details) async {
                      if (details.files.isNotEmpty) {
                        await loadMultipleFilePaths(
                          details.files.map((f) => f.path).toList(),
                          setDlgState,
                        );
                      }
                    },
                    onDragEntered: (_) => setDlgState(() {}),
                    onDragExited: (_) => setDlgState(() {}),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF14B8A6).withValues(alpha: 0.5),
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.drive_folder_upload,
                                  color: Color(0xFF2DD4BF), size: 30),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  statusMessage,
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 12.5),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              ElevatedButton.icon(
                                onPressed: () => pickFilesFromWindows(
                                  setDlgState,
                                  forcedRole: 'cutlist',
                                ),
                                icon: const Icon(Icons.description,
                                    color: Colors.black, size: 17),
                                label: Text(
                                  cutListFileName == null
                                      ? '1. ملف التقطيع (.txt / .csv)'
                                      : '✓ التقطيع: $cutListFileName',
                                  style: const TextStyle(
                                      color: Colors.black,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF2DD4BF),
                                ),
                              ),
                              ElevatedButton.icon(
                                onPressed: () => pickFilesFromWindows(
                                  setDlgState,
                                  forcedRole: 'cabinet',
                                ),
                                icon: const Icon(Icons.architecture,
                                    color: Colors.black, size: 17),
                                label: Text(
                                  cabinetFileName == null
                                      ? '2. ملف الوحدة الأصلي (.pb-cab)'
                                      : '✓ الوحدة: $cabinetFileName',
                                  style: const TextStyle(
                                      color: Colors.black,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.amberAccent,
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    pickFilesFromWindows(setDlgState),
                                icon: const Icon(Icons.folder_open,
                                    size: 17, color: Color(0xFF2DD4BF)),
                                label: const Text(
                                  'تحديد الملفين معاً',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: inputCtrl,
                    maxLines: 2,
                    onChanged: (_) => reparseCombined(setDlgState),
                    decoration: const InputDecoration(
                      hintText:
                          'اختياري: سطور قائمة التقطيع النصية يتم دمجها مع ملف الوحدة تلقائياً...',
                      isDense: true,
                      filled: true,
                      fillColor: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: parsedPreview.isEmpty
                        ? Center(
                            child: Text(
                              cabinetFileName != null && cutListFileName == null
                                  ? 'تم ربط ملف الوحدة الأصلي ($cabinetFileName) — اسحب الآن ملف التقطيع (.txt) لعرض القطع مدمجة.'
                                  : 'اختر أو اسحب ملف التقطيع وملف الوحدة الأصلي لعرض القطع ومعادلات الغاطس والخلوص.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white54),
                            ),
                          )
                        : ListView.separated(
                            itemCount: parsedPreview.length,
                            separatorBuilder: (_, __) =>
                                const Divider(color: Colors.white10),
                            itemBuilder: (_, idx) {
                              final p = parsedPreview[idx];
                              return ListTile(
                                dense: true,
                                title: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        p.arabicTitle,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${p.width.toStringAsFixed(1)} × ${p.height.toStringAsFixed(1)} سم  |  العدد: ${p.count}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12.5,
                                        color: Color(0xFF2DD4BF),
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Text(
                                    '${p.material} • ${p.codes}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: Colors.amberAccent,
                                    ),
                                  ),
                                ),
                                trailing: IconButton(
                                  tooltip: 'معادلة المقاس وطريقة التركيب',
                                  icon: const Icon(
                                    Icons.calculate_outlined,
                                    color: Color(0xFF2DD4BF),
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    showDialog(
                                      context: context,
                                      builder: (infoCtx) => AlertDialog(
                                        backgroundColor:
                                            const Color(0xFF161F30),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        title: Text(
                                          p.arabicTitle,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF2DD4BF),
                                          ),
                                        ),
                                        content: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'المقاس: ${p.width.toStringAsFixed(1)} × ${p.height.toStringAsFixed(1)} سم  (العدد: ${p.count})',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.amberAccent,
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                            Container(
                                              width: double.infinity,
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF0F172A),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: const Color(0xFF14B8A6)
                                                      .withValues(alpha: 0.4),
                                                ),
                                              ),
                                              child: Text(
                                                'طريقة الحساب / المعادلة:\n${p.equation}',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                            Text(
                                              'التركيب: ${p.installSteps}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF99F6E4),
                                              ),
                                            ),
                                          ],
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(infoCtx),
                                            child: const Text(
                                              'إغلاق',
                                              style: TextStyle(
                                                  color: Color(0xFF2DD4BF)),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: parsedPreview.isEmpty
                          ? null
                          : () {
                              setState(() {
                                _differentSheets = true;
                                for (final oldRow in _rows) {
                                  oldRow.dispose();
                                }
                                _rows.clear();
                                for (final p in parsedPreview) {
                                  _rows.add(
                                    _CutRowItem(
                                      name: p.arabicTitle,
                                      width: p.width.toString(),
                                      height: p.height.toString(),
                                      count: p.count.toString(),
                                      material: _normalizeMaterial(p.material),
                                      code: _normalizeCode(p.codes),
                                      edgeL1: p.edgeL1,
                                      edgeL2: p.edgeL2,
                                      edgeW1: p.edgeW1,
                                      edgeW2: p.edgeW2,
                                      equation: p.equation,
                                      installSteps: p.installSteps,
                                    ),
                                  );
                                }
                              });
                              inputCtrl.dispose();
                              Navigator.pop(ctx);
                            },
                      icon: const Icon(Icons.playlist_add_check,
                          color: Colors.black),
                      label: const Text(
                        'إدراج القطع في جدول حساب الألواح',
                        style: TextStyle(
                            color: Colors.black, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2DD4BF)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _calculateSheets() {
    final List<Map<String, dynamic>> rawCutList = [];

    for (int i = 0; i < _rows.length; i++) {
      final r = _rows[i];
      final w = double.tryParse(r.widthCtrl.text.trim());
      final h = double.tryParse(r.heightCtrl.text.trim());
      final c = int.tryParse(r.countCtrl.text.trim()) ?? 1;
      if (w == null || h == null || w <= 0 || h <= 0 || c <= 0) continue;

      final partName = r.nameCtrl.text.trim().isEmpty
          ? 'قطعة #${i + 1}'
          : r.nameCtrl.text.trim();
      final mat = _differentSheets ? r.material : _defaultMaterial;

      final bool hasExplicitEdges =
          r.edgeL1 || r.edgeL2 || r.edgeW1 || r.edgeW2;
      final bool eL1 = hasExplicitEdges
          ? r.edgeL1
          : (r.code == 'شريط طول 1' ||
              r.code == 'شريط طول 2' ||
              r.code == 'شريط 3 جوانب' ||
              r.code == 'شريط 4 جوانب');
      final bool eL2 = hasExplicitEdges
          ? r.edgeL2
          : (r.code == 'شريط طول 2' ||
              r.code == 'شريط 3 جوانب' ||
              r.code == 'شريط 4 جوانب');
      final bool eW1 = hasExplicitEdges
          ? r.edgeW1
          : (r.code == 'شريط 3 جوانب' || r.code == 'شريط 4 جوانب');
      final bool eW2 = hasExplicitEdges ? r.edgeW2 : (r.code == 'شريط 4 جوانب');

      rawCutList.add({
        'partName':
            _showEdgeCode && r.code != 'بدون' ? '$partName (${r.code})' : partName,
        'material': mat,
        'width': w,
        'height': h,
        'count': c,
        'hasGrain': !_allowRotation,
        'edgeL1': eL1,
        'edgeL2': eL2,
        'edgeW1': eW1,
        'edgeW2': eW2,
        'equation': r.equation,
        'installSteps': r.installSteps,
      });
    }

    if (rawCutList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل عرض وارتفاع لقطعة واحدة على الأقل')),
      );
      return;
    }

    final engine = NestingEngine(
      sheetLength: double.tryParse(_sheetLCtrl.text.trim()) ?? 244.0,
      sheetWidth: double.tryParse(_sheetWCtrl.text.trim()) ?? 122.0,
      kerf: double.tryParse(_kerfCtrl.text.trim()) ?? 0.4,
      ignoreGrainRotation: _allowRotation,
    );

    final pieces = NestingEngine.expandCutList(rawCutList);
    final result = engine.optimize(pieces);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CuttingResultsScreen(
          projectName: widget.projectName,
          clientName: widget.clientName,
          result: result,
          companyProfile: widget.companyProfile,
          sourceLabel: 'حساب عدد الألواح / استيراد PolyBoard',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeDefaultMaterial = _normalizeMaterial(_defaultMaterial);

    return Scaffold(
      appBar: AppBar(
        title: const Text('حساب عدد الألواح'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF161F30),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 16,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text('القطع',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                      OutlinedButton.icon(
                        onPressed: _openPolyBoardImporter,
                        icon: const Icon(Icons.upload_file,
                            size: 18, color: Color(0xFF2DD4BF)),
                        label: const Text('استيراد / شرح ملف PolyBoard'),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: _differentSheets,
                            activeTrackColor: const Color(0xFF14B8A6),
                            onChanged: (v) =>
                                setState(() => _differentSheets = v),
                          ),
                          const Text('ألواح مختلفة'),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: _showEdgeCode,
                            activeTrackColor: const Color(0xFF14B8A6),
                            onChanged: (v) => setState(() => _showEdgeCode = v),
                          ),
                          const Text('رمز الشريط / المفحار'),
                        ],
                      ),
                      if (!_differentSheets)
                        SizedBox(
                          width: 210,
                          child: DropdownButtonFormField<String>(
                            value: safeDefaultMaterial,
                            dropdownColor: const Color(0xFF1E293B),
                            decoration: const InputDecoration(
                              labelText: 'خامة اللوح',
                              isDense: true,
                              filled: true,
                              fillColor: Color(0xFF0F172A),
                            ),
                            items: _materials
                                .map((m) => DropdownMenuItem(
                                    value: m,
                                    child: Text(m,
                                        style: const TextStyle(fontSize: 12))))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _defaultMaterial = v);
                              }
                            },
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ...List.generate(_rows.length, (i) {
                    final r = _rows[i];
                    final safeRowMat = _normalizeMaterial(r.material);
                    final safeRowCode = _normalizeCode(r.code);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          SizedBox(width: 26, child: Text('${i + 1}')),
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: r.nameCtrl,
                              decoration: const InputDecoration(
                                hintText: 'اسم القطعة',
                                isDense: true,
                                filled: true,
                                fillColor: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: r.widthCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                hintText: 'العرض',
                                isDense: true,
                                filled: true,
                                fillColor: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: r.heightCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                hintText: 'الارتفاع',
                                isDense: true,
                                filled: true,
                                fillColor: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 75,
                            child: TextField(
                              controller: r.countCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                hintText: 'العدد',
                                isDense: true,
                                filled: true,
                                fillColor: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          if (_differentSheets) ...[
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 165,
                              child: DropdownButtonFormField<String>(
                                value: safeRowMat,
                                isExpanded: true,
                                dropdownColor: const Color(0xFF1E293B),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  filled: true,
                                  fillColor: Color(0xFF0F172A),
                                ),
                                items: _materials
                                    .map((m) => DropdownMenuItem(
                                        value: m,
                                        child: Text(m,
                                            style:
                                                const TextStyle(fontSize: 11))))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) setState(() => r.material = v);
                                },
                              ),
                            ),
                          ],
                          if (_showEdgeCode) ...[
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 145,
                              child: DropdownButtonFormField<String>(
                                value: safeRowCode,
                                isExpanded: true,
                                dropdownColor: const Color(0xFF1E293B),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  filled: true,
                                  fillColor: Color(0xFF0F172A),
                                ),
                                items: _codes
                                    .map((c) => DropdownMenuItem(
                                        value: c,
                                        child: Text(c,
                                            style:
                                                const TextStyle(fontSize: 11))))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() {
                                      r.code = v;
                                      _syncEdgesFromCode(r);
                                    });
                                  }
                                },
                              ),
                            ),
                          ],
                          IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.redAccent),
                            onPressed:
                                _rows.length > 1 ? () => _removeRow(i) : null,
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: _addRow,
                    icon: const Icon(Icons.add),
                    label: const Text('إضافة قطعة'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF161F30),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white10),
              ),
              child: Wrap(
                spacing: 14,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 130,
                    child: TextField(
                      controller: _sheetLCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'طول اللوح',
                          isDense: true,
                          filled: true,
                          fillColor: Color(0xFF0F172A)),
                    ),
                  ),
                  SizedBox(
                    width: 130,
                    child: TextField(
                      controller: _sheetWCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'عرض اللوح',
                          isDense: true,
                          filled: true,
                          fillColor: Color(0xFF0F172A)),
                    ),
                  ),
                  SizedBox(
                    width: 130,
                    child: TextField(
                      controller: _kerfCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'المنشار (سم)',
                          isDense: true,
                          filled: true,
                          fillColor: Color(0xFF0F172A)),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        value: _allowRotation,
                        activeTrackColor: const Color(0xFF14B8A6),
                        onChanged: (v) => setState(() => _allowRotation = v),
                      ),
                      const Text('السماح بالتدوير'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: ElevatedButton.icon(
                onPressed: _calculateSheets,
                icon: const Icon(Icons.content_cut, color: Colors.black),
                label: Text(
                  'حساب الألواح ($_totalPieces قطعة)',
                  style: const TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                      fontSize: 15),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2DD4BF),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}