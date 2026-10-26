import '../../../../../../core/utils/json_reader.dart';
import 'bom_detail_dto.dart';

class BomHeaderDto {
  const BomHeaderDto({
    required this.id,
    required this.bomCode,
    required this.finishedProductId,
    this.finishedProductName,
    this.finishedProductCode,
    this.finishedProductUnit,
    this.versionNo = '1.0',
    this.batchSize = 1000.0,
    required this.effectiveFrom,
    this.effectiveTo,
    this.notes,
    this.isActive = true,
    this.items = const [],
  });

  final int id;
  final String bomCode;
  final int finishedProductId;
  final String? finishedProductName;
  final String? finishedProductCode;
  final String? finishedProductUnit;
  final String versionNo;
  final double batchSize;
  final DateTime effectiveFrom;
  final DateTime? effectiveTo;
  final String? notes;
  final bool isActive;
  final List<BomDetailDto> items;

  /// Total recipe cost to manufacture this batch size
  double get totalBatchCost => items.fold(0.0, (sum, item) => sum + item.itemCost);

  /// Production cost per unit
  double get costPerUnit => batchSize > 0 ? totalBatchCost / batchSize : 0.0;

  /// Total component count in recipe
  int get componentCount => items.length;

  /// Whether this BOM recipe is currently in its active validity period
  bool get isEffectiveNow {
    if (!isActive) return false;
    final now = DateTime.now();
    final afterStart = effectiveFrom.isBefore(now) || effectiveFrom.isAtSameMomentAs(now);
    final beforeEnd = effectiveTo == null || effectiveTo!.isAfter(now);
    return afterStart && beforeEnd;
  }

  factory BomHeaderDto.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader(json);

    final id = reader.getInt('id', aliases: ['Id', 'BOMHeaderId', 'bomHeaderId', 'BOMId', 'bomId']);
    var bCode = reader.getString('bomCode', aliases: ['BOMCode', 'code', 'Code', 'number', 'Number']);
    if (bCode.isEmpty && id > 0) {
      bCode = 'BOM-${id.toString().padLeft(4, '0')}';
    }

    String? prodName = reader.getOptionalString('finishedProductName', aliases: ['FinishedProductName', 'productName', 'ProductName']);
    if (prodName == null) {
      final pMap = reader.getMap('product', aliases: ['Product', 'finishedProduct', 'FinishedProduct']);
      if (pMap != null) {
        prodName = pMap['name']?.toString() ?? pMap['productName']?.toString();
      }
    }

    final rawItems = reader.getList('items', aliases: ['BOMDetails', 'bomDetails', 'details', 'Details']);
    final itemList = rawItems
        .whereType<Map<String, dynamic>>()
        .map((e) => BomDetailDto.fromJson(e))
        .toList();

    return BomHeaderDto(
      id: id,
      bomCode: bCode,
      finishedProductId: reader.getInt('finishedProductId', aliases: ['FinishedProductId', 'productId', 'ProductId']),
      finishedProductName: prodName,
      finishedProductCode: reader.getOptionalString('finishedProductCode', aliases: ['FinishedProductCode', 'productCode', 'ProductCode']),
      finishedProductUnit: reader.getOptionalString('finishedProductUnit', aliases: ['FinishedProductUnit', 'unit', 'Unit']),
      versionNo: reader.getString('versionNo', aliases: ['VersionNo', 'version', 'Version'], defaultValue: '1.0'),
      batchSize: reader.getDouble('batchSize', aliases: ['BatchSize', 'batch', 'Batch'], defaultValue: 1000.0),
      effectiveFrom: reader.getDateTime('effectiveFrom', aliases: ['EffectiveFrom', 'date', 'Date', 'createdAt', 'CreatedAt']) ?? DateTime.now(),
      effectiveTo: reader.getDateTime('effectiveTo', aliases: ['EffectiveTo']),
      notes: reader.getOptionalString('notes', aliases: ['Notes', 'remarks', 'Remarks']),
      isActive: reader.getBool('isActive', aliases: ['IsActive'], defaultValue: true),
      items: itemList,
    );
  }

  Map<String, dynamic> toApiJson({int createdBy = 1, bool isUpdate = false}) {
    return {
      if (isUpdate && id > 0) 'id': id,
      'bomCode': bomCode,
      'finishedProductId': finishedProductId,
      'batchSize': batchSize > 0 ? batchSize : 1.0,
      if (notes != null && notes!.isNotEmpty) 'notes': notes,
      'createdBy': createdBy,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      if (id > 0) 'id': id,
      'bomCode': bomCode,
      'finishedProductId': finishedProductId,
      if (finishedProductName != null) 'finishedProductName': finishedProductName,
      if (finishedProductCode != null) 'finishedProductCode': finishedProductCode,
      if (finishedProductUnit != null) 'finishedProductUnit': finishedProductUnit,
      'versionNo': versionNo,
      'batchSize': batchSize,
      'effectiveFrom': effectiveFrom.toIso8601String(),
      if (effectiveTo != null) 'effectiveTo': effectiveTo!.toIso8601String(),
      if (notes != null) 'notes': notes,
      'isActive': isActive,
      'items': items.map((e) => e.toJson()).toList(),
    };
  }

  BomHeaderDto copyWith({
    int? id,
    String? bomCode,
    int? finishedProductId,
    String? finishedProductName,
    String? finishedProductCode,
    String? finishedProductUnit,
    String? versionNo,
    double? batchSize,
    DateTime? effectiveFrom,
    DateTime? effectiveTo,
    String? notes,
    bool? isActive,
    List<BomDetailDto>? items,
  }) {
    return BomHeaderDto(
      id: id ?? this.id,
      bomCode: bomCode ?? this.bomCode,
      finishedProductId: finishedProductId ?? this.finishedProductId,
      finishedProductName: finishedProductName ?? this.finishedProductName,
      finishedProductCode: finishedProductCode ?? this.finishedProductCode,
      finishedProductUnit: finishedProductUnit ?? this.finishedProductUnit,
      versionNo: versionNo ?? this.versionNo,
      batchSize: batchSize ?? this.batchSize,
      effectiveFrom: effectiveFrom ?? this.effectiveFrom,
      effectiveTo: effectiveTo ?? this.effectiveTo,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
      items: items ?? this.items,
    );
  }
}
