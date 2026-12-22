/// Someone you have a booking with. Deliberately has no phone, email or address.
class Connection {
  Connection.fromJson(Map<String, dynamic> j)
      : bookingId = j['bookingId'].toString(),
        name = j['name'] as String,
        isWorker = j['role'] == 'worker',
        trade = j['trade'] as String?,
        rating = (j['rating'] as num?)?.toDouble(),
        jobsDone = (j['jobsDone'] as num?)?.toInt(),
        service = j['service'] as String,
        status = j['status'] as String,
        scheduledAt = DateTime.tryParse('${j['scheduledAt']}')?.toLocal(),
        price = (j['price'] as num?)?.toInt(),
        canConnect = j['canConnect'] == true;

  final String bookingId, name, service, status;
  final bool isWorker, canConnect;
  final String? trade;
  final double? rating;
  final int? jobsDone, price;
  final DateTime? scheduledAt;
}

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.mine,
    required this.text,
    this.at,
    this.clientId,
    this.failed = false,
  });

  ChatMessage.fromJson(Map<String, dynamic> j)
      : id = j['id'].toString(),
        mine = j['mine'] == true,
        text = j['text'] as String,
        at = DateTime.tryParse('${j['at']}')?.toLocal(),
        clientId = j['clientId'] as String?;

  /// Empty while the server has not confirmed the message yet.
  final String id;
  final bool mine;
  final String text;
  DateTime? at;
  final String? clientId;
  bool failed = false;

  bool get pending => id.isEmpty;
}
