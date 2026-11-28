enum CustomOrderStatus {
  diajukan, // pending - Diajukan oleh customer, menunggu harga penawaran admin
  dalamReview, // legacy / review teknis
  quotationTerkirim, // quoted - Penawaran harga resmi terkirim dari admin
  disetujui, // accepted - Disetujui & otomatis menjadi Pesanan PO
  ditolak, // rejected - Penawaran ditolak
}

class CustomOrderModel {
  final String id;
  final String rfqNumber;
  final String? machineId;
  final String companyName;
  final String contactPerson;
  final String phone;
  final String email;
  final String machineType; // machine_name
  final String targetCapacity; // desired_capacity
  final String desiredDimension; // desired_dimension
  final String electricalSpecs; // power_source
  final int quantity;
  final String deliveryAddress;
  final String customFeatures; // notes
  final String budgetRange; // deprecated/optional, default ''
  final String requestDate;
  CustomOrderStatus status;
  final double? quotedPriceAmount;
  String? quotationPrice; // formatted Rupiah e.g. Rp 115.000.000
  String? quotationNotes; // admin_notes
  String? attachmentFileName;
  final String? attachmentUrl;
  final String? orderId;
  final String? orderCode;
  final String? imageUrl;

  CustomOrderModel({
    required this.id,
    required this.rfqNumber,
    this.machineId,
    required this.companyName,
    required this.contactPerson,
    required this.phone,
    required this.email,
    required this.machineType,
    required this.targetCapacity,
    this.desiredDimension = '',
    required this.electricalSpecs,
    this.quantity = 1,
    this.deliveryAddress = '',
    required this.customFeatures,
    this.budgetRange = '',
    required this.requestDate,
    required this.status,
    this.quotedPriceAmount,
    this.quotationPrice,
    this.quotationNotes,
    this.attachmentFileName,
    this.attachmentUrl,
    this.orderId,
    this.orderCode,
    this.imageUrl,
  });

  static String formatRupiah(double amount) {
    final formatted = amount
        .toStringAsFixed(0)
        .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
    return 'Rp $formatted';
  }

  factory CustomOrderModel.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status'] ?? 'pending')
        .toString()
        .toLowerCase()
        .trim();
    CustomOrderStatus parsedStatus;
    switch (rawStatus) {
      case 'quoted':
      case 'quotation_terkirim':
        parsedStatus = CustomOrderStatus.quotationTerkirim;
        break;
      case 'accepted':
      case 'disetujui':
        parsedStatus = CustomOrderStatus.disetujui;
        break;
      case 'rejected':
      case 'ditolak':
        parsedStatus = CustomOrderStatus.ditolak;
        break;
      case 'in_review':
      case 'dalam_review':
        parsedStatus = CustomOrderStatus.dalamReview;
        break;
      case 'pending':
      default:
        parsedStatus = CustomOrderStatus.diajukan;
        break;
    }

    double? quotedAmount;
    final rawQuoted = json['quoted_price'];
    if (rawQuoted is num) {
      quotedAmount = rawQuoted.toDouble();
    } else if (rawQuoted != null) {
      quotedAmount = double.tryParse(rawQuoted.toString());
    }

    final formattedQuote = (quotedAmount != null && quotedAmount > 0)
        ? formatRupiah(quotedAmount)
        : null;

    final attachmentUrl = json['attachment_url']?.toString();
    String? attachmentName;
    if (attachmentUrl != null && attachmentUrl.isNotEmpty) {
      final segments = Uri.tryParse(attachmentUrl)?.pathSegments;
      if (segments != null && segments.isNotEmpty) {
        attachmentName = segments.last;
      } else {
        attachmentName = 'Lampiran_Sketsa';
      }
    }

    final rawQty = json['quantity'];
    int qty = 1;
    if (rawQty is int && rawQty > 0) {
      qty = rawQty;
    } else if (rawQty != null) {
      qty = int.tryParse(rawQty.toString()) ?? 1;
      if (qty <= 0) qty = 1;
    }

    final rawCreated = json['created_at']?.toString() ?? '';
    String formattedDate = rawCreated.trim();
    if (formattedDate.contains('T')) {
      formattedDate = formattedDate.split('T').first;
    } else if (RegExp(r'^\d{4}-\d{2}-\d{2}\s').hasMatch(formattedDate)) {
      formattedDate = formattedDate.split(' ').first;
    }

    return CustomOrderModel(
      id: json['id']?.toString() ?? '',
      rfqNumber:
          json['rfq_code']?.toString() ??
          json['rfq_number']?.toString() ??
          'RFQ',
      machineId: json['machine_id']?.toString(),
      companyName: json['company_name']?.toString() ?? '',
      contactPerson:
          json['contact_person']?.toString() ??
          json['contact_name']?.toString() ??
          '',
      phone: json['phone']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      machineType: json['machine_name']?.toString() ?? 'Mesin Custom',
      targetCapacity: json['desired_capacity']?.toString() ?? '-',
      desiredDimension: json['desired_dimension']?.toString() ?? '',
      electricalSpecs: json['power_source']?.toString() ?? '-',
      quantity: qty,
      deliveryAddress: json['delivery_address']?.toString() ?? '',
      customFeatures: json['notes']?.toString() ?? '',
      requestDate: formattedDate.isNotEmpty ? formattedDate : '-',
      status: parsedStatus,
      quotedPriceAmount: quotedAmount,
      quotationPrice: formattedQuote,
      quotationNotes: json['admin_notes']?.toString(),
      attachmentFileName: attachmentName,
      attachmentUrl: (attachmentUrl != null && attachmentUrl.isNotEmpty)
          ? attachmentUrl
          : null,
      orderId: json['order_id']?.toString(),
      orderCode: json['order_code']?.toString(),
      imageUrl: json['image_url']?.toString(),
    );
  }

  String get statusTitle {
    switch (status) {
      case CustomOrderStatus.diajukan:
        return "Menunggu Penawaran Admin";
      case CustomOrderStatus.dalamReview:
        return "Dalam Review Tim Teknik";
      case CustomOrderStatus.quotationTerkirim:
        return "Penawaran Harga Tersedia";
      case CustomOrderStatus.disetujui:
        return "Disetujui (Menjadi PO)";
      case CustomOrderStatus.ditolak:
        return "Ditolak";
    }
  }
}
