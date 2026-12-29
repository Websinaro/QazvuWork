import '../models/profile_models.dart';
import '../models/worker_details.dart';
import 'auth_service.dart';
import 'backend.dart';

/// Profile, addresses, orders/jobs, tickets and support. All server-side.
class ProfileService {
  ProfileService._();

  static Future<ProfileData> profile() async {
    final p = ProfileData.fromJson(await Backend.call('/profile'));
    AuthService.userName.value = p.name;
    return p;
  }

  static Future<void> update(Map<String, dynamic> body) =>
      Backend.call('/profile', method: 'PATCH', body: body);

  static Future<void> changeEmail(String email, String password) =>
      Backend.call('/profile/email',
          method: 'POST', body: {'email': email, 'password': password});

  static Future<void> changePhone(String phone, String password) =>
      Backend.call('/profile/phone',
          method: 'POST', body: {'phone': phone, 'password': password});

  static Future<void> changePassword(String current, String next) =>
      Backend.call('/profile/password',
          method: 'POST',
          body: {'currentPassword': current, 'newPassword': next});

  static Future<WorkerDetails> details() async =>
      WorkerDetails.fromJson(await Backend.call('/profile/details'));

  static Future<void> saveDetails({
    required String about,
    required int? price,
    required List<String> languages,
    required List<Experience> experience,
  }) =>
      Backend.call('/profile/details', method: 'PUT', body: {
        'about': about,
        'price': price,
        'languages': languages,
        'experience': [for (final e in experience) e.toJson()],
      });

  static Future<WorkerDetails> addWorkPhoto(
          String filePath, String description) async =>
      WorkerDetails.fromJson(await Backend.upload(
          '/profile/work-photos', {'description': description},
          filePath: filePath));

  static Future<WorkerDetails> editWorkPhoto(
          String id, String description) async =>
      WorkerDetails.fromJson(await Backend.call(
          '/profile/work-photos/${Uri.encodeComponent(id)}',
          method: 'PATCH',
          body: {'description': description}));

  static Future<WorkerDetails> deleteWorkPhoto(String id) async =>
      WorkerDetails.fromJson(await Backend.call(
          '/profile/work-photos/${Uri.encodeComponent(id)}',
          method: 'DELETE'));

  static Future<void> review(String orderId, int rating, String comment) =>
      Backend.call('/orders/${Uri.encodeComponent(orderId)}/review',
          method: 'POST', body: {'rating': rating, 'comment': comment});

  static Future<List<Address>> addresses() async =>
      Backend.items(await Backend.call('/addresses'))
          .map(Address.fromJson)
          .toList();

  static Future<void> saveAddress(String? id, Map<String, dynamic> body) =>
      id == null
          ? Backend.call('/addresses', method: 'POST', body: body)
          : Backend.call('/addresses/$id', method: 'PUT', body: body);

  static Future<void> deleteAddress(String id) =>
      Backend.call('/addresses/$id', method: 'DELETE');

  static Future<List<Order>> orders() async =>
      Backend.items(await Backend.call('/orders')).map(Order.fromJson).toList();

  static Future<void> cancelOrder(String id) =>
      Backend.call('/orders/$id/cancel', method: 'POST');

  /// Worker only: 'accepted', 'completed' or 'declined'.
  static Future<void> setOrderStatus(String id, String status) =>
      Backend.call('/orders/$id/status',
          method: 'POST', body: {'status': status});

  /// Worker only: allow or stop the customer tracking this booking.
  static Future<void> setTracking(String id, bool enabled) =>
      Backend.call('/orders/$id/tracking',
          method: 'POST', body: {'enabled': enabled});

  static Future<Map<String, dynamic>?> workerLocation(String id) async =>
      (await Backend.call('/orders/${Uri.encodeComponent(id)}/location'))[
          'position'] as Map<String, dynamic>?;

  /// Worker only. [stage]: on_the_way, arrived or more_days.
  static Future<void> setStage(String id, String stage,
          {DateTime? nextVisit, String note = ''}) =>
      Backend.call('/orders/$id/stage', method: 'POST', body: {
        'stage': stage,
        if (nextVisit != null)
          'nextVisitAt': nextVisit.toUtc().toIso8601String(),
        if (note.isNotEmpty) 'note': note,
      });

  /// Worker accepts; the position is only used for the travel charge.
  static Future<void> accept(String id, {double? lat, double? lng}) =>
      Backend.call('/orders/$id/status', method: 'POST', body: {
        'status': 'accepted',
        if (lat != null && lng != null) 'lat': lat,
        if (lat != null && lng != null) 'lng': lng,
      });

  /// Work is done: the server shows a code to the customer.
  static Future<void> finishJob(String id) =>
      Backend.call('/orders/$id/finish', method: 'POST', body: const {});

  static Future<void> verifyOtp(String id, String code) =>
      Backend.call('/orders/$id/otp', method: 'POST', body: {'code': code});

  static Future<void> submitBill(
    String id, {
    required int labour,
    required List<Map<String, Object>> parts,
    required int other,
    String otherNote = '',
    double? distanceKm,
  }) =>
      Backend.call('/orders/$id/bill', method: 'POST', body: {
        'labour': labour,
        'parts': parts,
        'other': other,
        if (otherNote.isNotEmpty) 'otherNote': otherNote,
        if (distanceKm != null) 'distanceKm': distanceKm,
      });

  /// Worker: create (or re-read) the QR for a billed job.
  static Future<Map<String, dynamic>> createPayment(String id) =>
      Backend.call('/orders/$id/payment', method: 'POST', body: const {});

  static Future<Map<String, dynamic>> payment(String id) =>
      Backend.call('/orders/$id/payment');

  /// Throws unless [code] is the payment QR of this booking's unpaid bill.
  static Future<Map<String, dynamic>> scanPayment(String id, String code) =>
      Backend.call('/orders/$id/payment/scan',
          method: 'POST', body: {'code': code});

  /// Test servers only (no payment keys set).
  static Future<void> simulatePaid(String id) async =>
      Backend.call('/orders/$id/simulate-paid');

  static Future<Map<String, dynamic>> payoutAccount() =>
      Backend.call('/payout-account');

  static Future<Map<String, dynamic>> savePayoutAccount(
          Map<String, dynamic> body) =>
      Backend.call('/payout-account', method: 'POST', body: body);

  static Future<List<Ticket>> tickets() async =>
      Backend.items(await Backend.call('/tickets'))
          .map(Ticket.fromJson)
          .toList();

  static Future<Ticket> ticket(String id) async =>
      Ticket.fromJson(await Backend.call('/tickets/$id'));

  static Future<void> createTicket(String subject, String message) =>
      Backend.call('/tickets',
          method: 'POST', body: {'subject': subject, 'message': message});

  static Future<void> reply(String id, String text) =>
      Backend.call('/tickets/$id/messages',
          method: 'POST', body: {'text': text});

  static Future<Map<String, dynamic>> support() => Backend.call('/support');
}
