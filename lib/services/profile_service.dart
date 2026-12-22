import '../models/profile_models.dart';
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
