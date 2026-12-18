import '../l10n/tr.dart';
import 'pc_build.dart';

/// Stages of a request, as stored by the service center (PCService).
enum RequestStatus {
  pending('Waiting for a technician'),
  accepted('Accepted'),
  preparing('Preparing components'),
  assembling('Assembling'),
  testing('Testing'),
  ready('Ready for collection'),
  delivering('On the way to you'),
  completed('Completed'),
  cancelled('Cancelled');

  const RequestStatus(this.label);

  final String label;

  bool get isClosed => this == completed || this == cancelled;

  static RequestStatus parse(Object? value) => values.firstWhere(
    (s) => s.name == value,
    orElse: () => throw FormatException(tr('Unknown status "{0}"', [value])),
  );
}

DateTime? _date(Object? value) => value is String ? DateTime.tryParse(value)?.toLocal() : null;
String _text(Object? value) => value is String ? value : '';
List<Map<String, dynamic>> _maps(Object? value) => [
  if (value is List)
    for (final item in value)
      if (item is Map) Map<String, dynamic>.from(item),
];

/// An assembly request sent to the service center (table service_orders).
class ServiceRequest {
  const ServiceRequest({
    required this.id,
    required this.number,
    required this.computerName,
    required this.status,
    required this.createdAt,
    this.buildId,
    this.technicianName,
    this.technicianNotes = '',
    this.notes = '',
    this.componentCost = 0,
    this.serviceCost = 0,
    this.discount = 0,
    this.totalCost = 0,
    this.isPaid = false,
    this.deadline,
    this.cancelReason,
    this.isDelivery = false,
    this.deliveryAddress,
    this.deliveryTime,
    this.deliveryFee = 0,
    this.deliveryPhoto,
    this.deliveredAt,
  });

  final String id;
  final int number;

  /// Id of the saved build on this phone.
  final String? buildId;
  final String computerName;
  final RequestStatus status;
  final String? technicianName;
  final String technicianNotes;
  final String notes;
  final double componentCost;
  final double serviceCost;
  final double discount;
  final double totalCost;
  final bool isPaid;
  final DateTime? deadline;
  final String? cancelReason;
  final DateTime createdAt;

  /// The computer is brought to [deliveryAddress] instead of being collected.
  final bool isDelivery;
  final String? deliveryAddress;
  final String? deliveryTime;

  /// Already included in [serviceCost]; shown as a separate line.
  final double deliveryFee;

  /// Photo taken by the courier at the handover.
  final String? deliveryPhoto;
  final DateTime? deliveredAt;

  String get displayId => 'PCS-$number';

  String get statusLabel => switch (status) {
    RequestStatus.ready when isDelivery => 'Ready, waiting for the courier',
    RequestStatus.completed when isDelivery => 'Delivered',
    _ => status.label,
  };

  factory ServiceRequest.fromJson(Map<String, dynamic> json) {
    double money(String key) => (json[key] as num?)?.toDouble() ?? 0;
    return ServiceRequest(
      id: json['id'] as String,
      number: (json['order_number'] as num).toInt(),
      buildId: json['build_id'] as String?,
      computerName: _text(json['computer_name']),
      status: RequestStatus.parse(json['status']),
      technicianName: json['technician_name'] as String?,
      technicianNotes: _text(json['technician_notes']),
      notes: _text(json['customer_notes']),
      componentCost: money('component_cost'),
      serviceCost: money('service_cost'),
      discount: money('discount'),
      totalCost: money('total_cost'),
      isPaid: json['payment_status'] == 'paid',
      deadline: _date(json['deadline']),
      cancelReason: json['cancel_reason'] as String?,
      createdAt: _date(json['created_at']) ?? DateTime.now(),
      isDelivery: json['delivery_method'] == 'delivery',
      deliveryAddress: json['delivery_address'] as String?,
      deliveryTime: json['delivery_time'] as String?,
      deliveryFee: money('delivery_fee'),
      deliveryPhoto: json['delivery_photo'] as String?,
      deliveredAt: _date(json['delivered_at']),
    );
  }

  /// Only product ids and quantities are sent. Prices come from the server,
  /// so a changed app cannot order at its own price.
  static List<Map<String, dynamic>> componentsOf(PcBuild build) => [
    for (final product in build.components.values) {'product_id': product.id, 'quantity': 1},
  ];
}

/// One line of the status history.
class RequestEvent {
  const RequestEvent({required this.status, required this.at, this.note});

  final RequestStatus status;
  final DateTime at;
  final String? note;

  factory RequestEvent.fromJson(Map<String, dynamic> json) => RequestEvent(
    status: RequestStatus.parse(json['to_status']),
    at: _date(json['created_at']) ?? DateTime.now(),
    note: json['note'] as String?,
  );
}

/// Digital PC Passport created by the technician after quality control.
class DigitalPassport {
  const DigitalPassport({
    required this.id,
    required this.code,
    required this.computerName,
    required this.technicianName,
    required this.components,
    required this.tests,
    this.assembledOn,
    this.nextMaintenance,
    this.recommendations = '',
  });

  final String id;
  final String code;
  final String computerName;
  final String technicianName;
  final DateTime? assembledOn;
  final DateTime? nextMaintenance;
  final String recommendations;
  final List<({String category, String name, String? serial})> components;
  final List<({String name, String status, String value, bool isSample})> tests;

  factory DigitalPassport.fromJson(Map<String, dynamic> json) => DigitalPassport(
    id: json['id'] as String,
    code: json['passport_code'] as String,
    computerName: _text(json['computer_name']),
    technicianName: _text(json['technician_name']),
    assembledOn: _date(json['assembly_date']),
    nextMaintenance: _date(json['next_maintenance_date']),
    recommendations: _text(json['recommendations']),
    components: [
      for (final c in _maps(json['components']))
        (category: _text(c['category']), name: _text(c['name']), serial: c['serial_number'] as String?),
    ],
    tests: [
      for (final t in _maps(json['test_results']))
        (
          name: _text(t['name']),
          status: _text(t['status']).replaceAll('_', ' '),
          value: _valueOf(t),
          isSample: t['is_sample'] == true,
        ),
    ],
  );

  /// "62" + "°C" → "62 °C"; text results get no unit.
  static String _valueOf(Map<String, dynamic> t) {
    final value = _text(t['measured_value']), unit = _text(t['unit']);
    final isNumber = double.tryParse(value.replaceAll(',', '.')) != null;
    return isNumber && unit.isNotEmpty ? '$value $unit' : value;
  }
}

/// Warranty or a later visit, shown under the passport.
typedef PassportExtras = ({
  List<({String title, DateTime? until})> warranties,
  List<({DateTime? date, String services})> visits,
});

PassportExtras passportExtras(Object? warranties, Object? records) => (
  warranties: [for (final w in _maps(warranties)) (title: _text(w['title']), until: _date(w['ends_on']))],
  visits: [
    for (final r in _maps(records))
      (date: _date(r['service_date']), services: [if (r['services'] case final List list) ...list].join(', ')),
  ],
);
