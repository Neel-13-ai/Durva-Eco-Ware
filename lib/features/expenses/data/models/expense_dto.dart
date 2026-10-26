class ExpenseDto {
  final int id;
  final String expenseNumber;
  final int expenseCategoryId;
  final String? categoryName;
  final int? warehouseId;
  final String? warehouseName;
  final DateTime expenseDate;
  final String? description;
  final double amount;
  final int paymentMethodId;
  final String? paymentMethodName;
  final String? vendorName;
  final String? referenceNo;
  final String? createdBy;
  final bool isActive;

  const ExpenseDto({
    required this.id,
    required this.expenseNumber,
    required this.expenseCategoryId,
    this.categoryName,
    this.warehouseId,
    this.warehouseName,
    required this.expenseDate,
    this.description,
    required this.amount,
    required this.paymentMethodId,
    this.paymentMethodName,
    this.vendorName,
    this.referenceNo,
    this.createdBy,
    this.isActive = true,
  });

  factory ExpenseDto.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic val) {
      if (val == null) return DateTime.now();
      if (val is DateTime) return val;
      return DateTime.tryParse(val.toString()) ?? DateTime.now();
    }

    return ExpenseDto(
      id: json['id'] as int? ?? json['Id'] as int? ?? json['expenseId'] as int? ?? json['ExpenseId'] as int? ?? 0,
      expenseNumber: json['expenseNumber']?.toString() ?? json['ExpenseNumber']?.toString() ?? '',
      expenseCategoryId: json['expenseCategoryId'] as int? ?? json['ExpenseCategoryId'] as int? ?? 0,
      categoryName: json['categoryName']?.toString() ?? json['CategoryName']?.toString(),
      warehouseId: json['warehouseId'] as int? ?? json['WarehouseId'] as int?,
      warehouseName: json['warehouseName']?.toString() ?? json['WarehouseName']?.toString(),
      expenseDate: parseDate(json['expenseDate'] ?? json['ExpenseDate']),
      description: json['description']?.toString() ?? json['Description']?.toString(),
      amount: (json['amount'] as num? ?? json['Amount'] as num?)?.toDouble() ?? 0.0,
      paymentMethodId: json['paymentMethodId'] as int? ?? json['PaymentMethodId'] as int? ?? 0,
      paymentMethodName: json['paymentMethodName']?.toString() ?? json['PaymentMethodName']?.toString(),
      vendorName: json['vendorName']?.toString() ?? json['VendorName']?.toString(),
      referenceNo: json['referenceNo']?.toString() ?? json['ReferenceNo']?.toString(),
      createdBy: (json['createdBy'] ?? json['CreatedBy'])?.toString(),
      isActive: json['isActive'] as bool? ?? json['IsActive'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toApiJson({int createdBy = 1, bool isUpdate = false}) {
    return {
      if (isUpdate && id > 0) 'id': id,
      'expenseNumber': expenseNumber,
      'expenseCategoryId': expenseCategoryId,
      if (warehouseId != null && warehouseId! > 0) 'warehouseId': warehouseId,
      'expenseDate': expenseDate.toIso8601String(),
      if (description != null && description!.isNotEmpty) 'description': description,
      'amount': amount,
      'paymentMethodId': paymentMethodId > 0 ? paymentMethodId : 1,
      if (vendorName != null && vendorName!.isNotEmpty) 'vendorName': vendorName,
      if (referenceNo != null && referenceNo!.isNotEmpty) 'referenceNo': referenceNo,
      'createdBy': createdBy,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != 0) 'id': id,
      'expenseNumber': expenseNumber,
      'expenseCategoryId': expenseCategoryId,
      if (categoryName != null) 'categoryName': categoryName,
      if (warehouseId != null) 'warehouseId': warehouseId,
      if (warehouseName != null) 'warehouseName': warehouseName,
      'expenseDate': expenseDate.toIso8601String(),
      if (description != null) 'description': description,
      'amount': amount,
      'paymentMethodId': paymentMethodId,
      if (paymentMethodName != null) 'paymentMethodName': paymentMethodName,
      if (vendorName != null) 'vendorName': vendorName,
      if (referenceNo != null) 'referenceNo': referenceNo,
      'isActive': isActive,
    };
  }

  ExpenseDto copyWith({
    int? id,
    String? expenseNumber,
    int? expenseCategoryId,
    String? categoryName,
    int? warehouseId,
    String? warehouseName,
    DateTime? expenseDate,
    String? description,
    double? amount,
    int? paymentMethodId,
    String? paymentMethodName,
    String? vendorName,
    String? referenceNo,
    String? createdBy,
    bool? isActive,
  }) {
    return ExpenseDto(
      id: id ?? this.id,
      expenseNumber: expenseNumber ?? this.expenseNumber,
      expenseCategoryId: expenseCategoryId ?? this.expenseCategoryId,
      categoryName: categoryName ?? this.categoryName,
      warehouseId: warehouseId ?? this.warehouseId,
      warehouseName: warehouseName ?? this.warehouseName,
      expenseDate: expenseDate ?? this.expenseDate,
      description: description ?? this.description,
      amount: amount ?? this.amount,
      paymentMethodId: paymentMethodId ?? this.paymentMethodId,
      paymentMethodName: paymentMethodName ?? this.paymentMethodName,
      vendorName: vendorName ?? this.vendorName,
      referenceNo: referenceNo ?? this.referenceNo,
      createdBy: createdBy ?? this.createdBy,
      isActive: isActive ?? this.isActive,
    );
  }
}
