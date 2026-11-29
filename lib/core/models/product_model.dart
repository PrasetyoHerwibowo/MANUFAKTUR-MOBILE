String _formatIndoDecimal(dynamic raw, String fallback) {
  final text = (raw ?? '').toString().trim();
  if (text.isEmpty) return fallback;
  return text
      .replaceAllMapped(RegExp(r'\b0\.(\d+)'), (m) => '0,${m[1]}')
      .replaceAllMapped(
        RegExp(r'(\d)\.(\d{1,2})(?!\d)'),
        (m) => '${m[1]},${m[2]}',
      );
}

class TechnicalSpec {
  final String
  tipe; // Commercial Espresso / Roaster / Industrial Grinder / etc.
  final String kapasitas; // e.g. 250 Cups/Hour or 5 kg/Batch or 500 kg/Jam
  final String sumberListrik; // 220V 1-Phase / 380V 3-Phase / Gas + 220V
  final String dayaListrik; // e.g. 4500 Watt
  final String dimensi; // e.g. 780 x 540 x 520 mm
  final String berat; // e.g. 68 kg
  final String
  materialBoiler; // Stainless Steel 304 / Dual Copper / Cast Iron Drum
  final String kapasitasBoiler; // e.g. 11 Liters
  final String? extraSpecs;

  String get material => materialBoiler;

  TechnicalSpec({
    required this.tipe,
    required this.kapasitas,
    required this.sumberListrik,
    required this.dayaListrik,
    required this.dimensi,
    required this.berat,
    required this.materialBoiler,
    required this.kapasitasBoiler,
    this.extraSpecs,
  });
}

class CoffeeCapacityModel {
  final String modelName; // e.g. 'Model 1 kg / Batch (Sample/Lab)'
  final String shortLabel; // '1 kg'
  final String capacity; // '1 kg / Batch (4 kg / Jam)'
  final String power; // '550 Watt'
  final double price; // 55000000
  final String scale; // 'Mikro / Lab (< 3 kg)', 'Komersial / UMKM (3 - 10 kg)', 'Industri (> 10 kg)'

  const CoffeeCapacityModel({
    required this.modelName,
    required this.shortLabel,
    required this.capacity,
    required this.power,
    required this.price,
    required this.scale,
  });
}

class ProductModel {
  final String id;
  final String name;
  final String category; // Kept for backwards compatibility
  final String? _commodity;
  String get commodity => _commodity ?? 'Kopi';

  final String? _processStage;
  String get processStage => _processStage ?? 'Hilir';

  final String? _machineType;
  String get machineType => _machineType ?? '';

  final String? modelCode; // Official Web Model Code (e.g. MDI-RS50, MDI-PL200)
  final String? function; // Machine primary function description

  String get modelCodeDisplay => (modelCode != null && modelCode!.isNotEmpty)
      ? modelCode!
      : (modelName != null && modelName!.isNotEmpty
            ? modelName!
            : (machineType.isNotEmpty ? machineType : 'MDI-UNIT'));

  String get functionPreview =>
      (function != null && function!.isNotEmpty) ? function! : description;

  final String?
  modelName; // Khusus kopi: model/kapasitas tertentu e.g. 'Model 5 kg / Batch'
  final String? capacityScale; // e.g. 'Mikro / Lab (< 3 kg)', 'Komersial / UMKM (3 - 10 kg)', 'Industri (> 10 kg)'
  final List<CoffeeCapacityModel>? _capacityModels;
  List<CoffeeCapacityModel> get capacityModels => _capacityModels ?? const [];

  final double price;
  final double rating;
  final int reviewsCount;
  final String imageUrl;
  final String description;
  final TechnicalSpec specifications;
  final String manualBookPdfName;
  final String videoReviewTitle;
  final String videoReviewDuration;
  final bool isCustomizable;
  final String stockStatus; // Sistem Pre-Order (PO)

  ProductModel({
    required this.id,
    required this.name,
    required this.category,
    String? commodity = 'Kopi',
    String? processStage = 'Hilir',
    String? machineType = '',
    this.modelCode,
    this.function,
    this.modelName,
    this.capacityScale,
    List<CoffeeCapacityModel>? capacityModels = const [],
    required this.price,
    required this.rating,
    required this.reviewsCount,
    required this.imageUrl,
    required this.description,
    required this.specifications,
    required this.manualBookPdfName,
    required this.videoReviewTitle,
    required this.videoReviewDuration,
    this.isCustomizable = true,
    this.stockStatus = '',
  }) : _commodity = commodity ?? 'Kopi',
       _processStage = processStage ?? 'Hilir',
       _machineType = machineType ?? '',
       _capacityModels = capacityModels ?? const [];

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    return ProductModel(
      id: (json['id'] ?? '').toString(),
      name: json['name'] ?? 'Mesin Manufaktur',
      category: json['category'] ?? 'Mesin Industri',
      commodity: json['commodity'] ?? 'Kopi',
      processStage: json['process_stage'] ?? 'Hulu',
      machineType: json['model_code'] ?? '',
      modelCode: json['model_code'],
      function: json['function'],
      modelName: json['model_code'],
      price: (json['price'] is num)
          ? (json['price'] as num).toDouble()
          : 50000000.0,
      rating: (json['rating'] is num)
          ? (json['rating'] as num).toDouble()
          : 4.9,
      reviewsCount: 18,
      imageUrl: json['image_url'] ?? 'https://images.unsplash.com/photo-1517256064527-09c73fc73e38?w=800&auto=format&fit=crop&q=80',
      description: json['description'] ?? json['function'] ?? '',
      specifications: TechnicalSpec(
        tipe: json['model_code'] ?? 'Industri',
        kapasitas: json['capacity'] ?? 'Standar Produksi',
        sumberListrik: '220V / 380V 3-Phase',
        dayaListrik: _formatIndoDecimal(json['power'], 'Sesuai Standar'),
        dimensi: _formatIndoDecimal(json['dimension'], 'Sesuai Spesifikasi'),
        berat: _formatIndoDecimal(json['weight'], 'Sesuai Spesifikasi'),
        materialBoiler:
            (json['material'] != null &&
                json['material'].toString().trim().isNotEmpty)
            ? json['material'].toString().trim()
            : 'Stainless Steel SUS 304 Food Grade',
        kapasitasBoiler: 'Tungku / Silinder Khusus',
        extraSpecs:
            (json['specifications'] is String &&
                (json['specifications'] as String).trim().isNotEmpty)
            ? (json['specifications'] as String).trim()
            : null,
      ),
      manualBookPdfName: 'Brosur_${json['model_code'] ?? 'MDI'}.pdf',
      videoReviewTitle: 'Uji Fungsi & Demo ${json['name'] ?? ''}',
      videoReviewDuration: '04:15',
      isCustomizable: true,
      stockStatus: '',
    );
  }
}
