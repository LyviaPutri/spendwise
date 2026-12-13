class Receipt {
  final int? id;               
  final int? expenseId;        
  final String imagePath;     
  final String note;
  final DateTime createdAt;    
  final double? extractedAmount; 

  Receipt({
    this.id,
    required this.expenseId,
    required this.imagePath,
    required this.note,
    required this.createdAt,
    this.extractedAmount,
  });

  factory Receipt.fromJson(Map<String, dynamic> json) {
    return Receipt(
      id: json['id'] as int?,
      expenseId: json['expense_id'] as int?,
      imagePath: json['file_path'] as String,
      note: (json['note'] as String?) ?? '',
      createdAt: DateTime.parse(json['captured_at'] as String),
      extractedAmount: (json['extracted_amount'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'expense_id': expenseId,
      'file_path': imagePath,
      'note': note,
      'captured_at': createdAt.toIso8601String(),
      'extracted_amount': extractedAmount,
    };
  }
}