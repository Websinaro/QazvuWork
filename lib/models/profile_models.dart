DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

class ProfileData {
  ProfileData.fromJson(Map<String, dynamic> j)
      : id = j['id'].toString(),
        name = j['name'] as String,
        email = j['email'] as String,
        phone = j['phone'] as String? ?? '',
        isWorker = j['role'] == 'professional',
        trade = j['trade'] as String?,
        available = j['available'] == true,
        rating = (j['rating'] as num?)?.toDouble() ?? 0,
        jobsDone = (j['jobsDone'] as num?)?.toInt() ?? 0,
        serviceRadiusKm = (j['serviceRadiusKm'] as num?)?.toInt();

  final String id, name, email, phone;
  final bool isWorker;
  final String? trade;
  final bool available;
  final double rating;
  final int jobsDone;
  final int? serviceRadiusKm;
}

class Address {
  Address.fromJson(Map<String, dynamic> j)
      : id = j['id'].toString(),
        label = j['label'] as String,
        line1 = j['line1'] as String,
        city = j['city'] as String,
        pincode = j['pincode'] as String,
        isDefault = j['isDefault'] == true;

  final String id, label, line1, city, pincode;
  final bool isDefault;
}

class Bill {
  Bill.fromJson(Map<String, dynamic> j)
      : distanceKm = (j['distanceKm'] as num?)?.toDouble() ?? 0,
        distanceAuto = j['distanceAuto'] == true,
        travel = (j['travel'] as num?)?.toInt() ?? 0,
        labour = (j['labour'] as num?)?.toInt() ?? 0,
        parts = [
          for (final p in (j['parts'] as List? ?? const []))
            (p['name'] as String, (p['price'] as num).toInt())
        ],
        other = (j['other'] as num?)?.toInt() ?? 0,
        otherNote = j['otherNote'] as String?,
        total = (j['total'] as num).toInt();

  final double distanceKm;
  final bool distanceAuto;
  final int travel, labour, other, total;
  final List<(String, int)> parts;
  final String? otherNote;
}

class Order {
  Order.fromJson(Map<String, dynamic> j)
      : id = j['id'].toString(),
        service = j['service'] as String,
        status = j['status'] as String,
        scheduledAt = _date(j['scheduledAt']),
        address = j['address'] as String? ?? '',
        price = (j['price'] as num?)?.toInt(),
        person = (j['workerName'] ?? j['customerName']) as String?,
        asWorker = j['customerName'] != null,
        trade = j['trade'] as String?,
        rating = (j['rating'] as num?)?.toDouble(),
        jobsDone = (j['jobsDone'] as num?)?.toInt(),
        createdAt = _date(j['createdAt']),
        acceptedAt = _date(j['acceptedAt']),
        completedAt = _date(j['completedAt']),
        cancelledAt = _date(j['cancelledAt']),
        rejected = j['status'] == 'declined' || j['cancelledBy'] == 'worker',
        trackingEnabled = j['trackingEnabled'] as bool?,
        issue = j['issue'] as String?,
        emergency = j['emergency'] == true,
        landmark = j['landmark'] as String?,
        lat = (j['lat'] as num?)?.toDouble(),
        lng = (j['lng'] as num?)?.toDouble(),
        stage = j['status'] == 'accepted' ? j['stage'] as String? : null,
        onTheWayAt = _date(j['onTheWayAt']),
        arrivedAt = _date(j['arrivedAt']),
        nextVisitAt = _date(j['nextVisitAt']),
        visitNote = j['visitNote'] as String?,
        completionOtp = j['completionOtp'] as String?,
        distanceKm = (j['distanceKm'] as num?)?.toDouble(),
        ratePer10Km = (j['ratePer10Km'] as num?)?.toInt(),
        paymentStatus = j['paymentStatus'] as String?,
        canReview = j['canReview'] == true,
        myRating = (j['myRating'] as num?)?.toInt(),
        bill = j['bill'] == null
            ? null
            : Bill.fromJson(j['bill'] as Map<String, dynamic>);

  final String id, service, status, address;
  final DateTime? scheduledAt;
  final int? price;

  /// The worker (for customers) or the customer (for workers).
  final String? person;

  /// True when the logged-in user is the worker of this booking.
  final bool asWorker;

  // Everything below is optional: null if the server does not send it.
  final String? trade;
  final double? rating;
  final int? jobsDone;
  final DateTime? createdAt, acceptedAt, completedAt, cancelledAt;
  final bool rejected;

  /// Whether the worker allows the customer to track them.
  final bool? trackingEnabled;

  final String? issue, landmark, visitNote;
  final bool emergency;

  /// Exact spot. The worker receives it only while the job is accepted.
  final double? lat, lng;

  /// Accepted job: null, on_the_way, arrived, more_days, otp or billing.
  final String? stage;
  final DateTime? onTheWayAt, arrivedAt, nextVisitAt;

  /// Sent only to the customer, while the worker is asking for it.
  final String? completionOtp;

  /// Sent to the worker for billing.
  final double? distanceKm;
  final int? ratePer10Km;
  final Bill? bill;

  /// null (no online payment), due or paid.
  final String? paymentStatus;

  final bool canReview;
  final int? myRating;
}

class TicketMessage {
  TicketMessage.fromJson(Map<String, dynamic> j)
      : fromSupport = j['from'] == 'support',
        text = j['text'] as String,
        at = _date(j['at']);

  final bool fromSupport;
  final String text;
  final DateTime? at;
}

class Ticket {
  Ticket.fromJson(Map<String, dynamic> j)
      : id = j['id'].toString(),
        subject = j['subject'] as String,
        open = j['status'] == 'open',
        createdAt = _date(j['createdAt']),
        messages = ((j['messages'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(TicketMessage.fromJson)
            .toList();

  final String id, subject;
  final bool open;
  final DateTime? createdAt;
  final List<TicketMessage> messages;
}
