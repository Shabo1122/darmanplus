import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/design_v2/money.dart';
import 'package:darmaan/presentation/home/patient/repository/doctor_discovery_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Persian money accepts both digit sets without changing PKR amounts',
    () {
      expect(parseAmountInput('۱۲۳۴٫۵۶'), 1234.56);
      expect(parseAmountInput('١٢٣٤.٥٦'), 1234.56);
      expect(parseAmountInput('۱۲۳۴٫۵۶۷'), isNull);
      expect(parseAmountInput('NaN'), isNull);
      expect(parseAmountInput('1e3'), isNull);
      expect(localizeAmountInput('1234.56', persian: true), '۱۲۳۴٫۵۶');
    },
  );

  test('authored Persian names display, cache and match discovery queries', () {
    final doctor = UserModel.fromMap({
      'uid': 'fixture-doctor',
      'role': 'doctor',
      'name': 'Sara Ahmadi',
      'name_fa': '  سارا احمدی ',
    });
    expect(doctor.displayName('fa'), 'سارا احمدی');
    expect(doctor.displayName('en'), 'Sara Ahmadi');
    expect(UserModel.fromMap(doctor.toMap()).displayName('fa'), 'سارا احمدی');
    expect(DoctorDiscoveryFilter('سارا').matches(doctor), isTrue);
    final legacy = UserModel(
      uid: 'legacy',
      name: 'Sara',
      role: UserRole.doctor,
    );
    expect(legacy.displayName('fa'), 'Sara');
  });
}
