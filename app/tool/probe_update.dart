import 'package:serversaku/services/update_service.dart';
Future<void> main() async {
  final r = await UpdateService().latest();
  print('result=$r newer=${r != null && UpdateService.isNewer(r.tag)}');
}
