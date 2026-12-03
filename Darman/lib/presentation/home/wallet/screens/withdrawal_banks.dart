part of 'doctor_withdrawal_screen.dart';

enum _WithdrawalCountry { pakistan, iran }

class _WithdrawalBank {
  const _WithdrawalBank.pakistan(this.name)
    : country = _WithdrawalCountry.pakistan,
      persianName = null;

  const _WithdrawalBank.iran(this.name, this.persianName)
    : country = _WithdrawalCountry.iran;

  final _WithdrawalCountry country;
  final String name;
  final String? persianName;
  bool get isOther => name.isEmpty;

  String label(BuildContext context) {
    if (isOther) return V2Strings.of(context)['walletOtherIranBank'];
    return usesPersian(context) ? persianName ?? name : name;
  }

  String requestName(String otherName) {
    if (country == _WithdrawalCountry.pakistan) return name;
    // The existing manual request stores a bank name. Include the destination
    // country for the reviewer without changing the RPC or ledger units.
    return 'Iran: ${isOther ? otherName : name}';
  }
}

String _normalizeBankSearch(String text) => text
    .toLowerCase()
    .replaceAll('ي', 'ی')
    .replaceAll('ك', 'ک')
    .replaceAll(RegExp(r'[\s\u200c\u200d]'), '');

const _withdrawalBanks = [
  _WithdrawalBank.pakistan('Allied Bank'),
  _WithdrawalBank.pakistan('Askari Bank'),
  _WithdrawalBank.pakistan('Bank Alfalah'),
  _WithdrawalBank.pakistan('Bank Al Habib'),
  _WithdrawalBank.pakistan('Bank Islami'),
  _WithdrawalBank.pakistan('Bank Makramah'),
  _WithdrawalBank.pakistan('Bank of Khyber'),
  _WithdrawalBank.pakistan('Bank of Punjab'),
  _WithdrawalBank.pakistan('Dubai Islamic Bank Pakistan'),
  _WithdrawalBank.pakistan('Faysal Bank'),
  _WithdrawalBank.pakistan('HabibMetro Bank'),
  _WithdrawalBank.pakistan('HBL'),
  _WithdrawalBank.pakistan('JS Bank'),
  _WithdrawalBank.pakistan('MCB Bank'),
  _WithdrawalBank.pakistan('MCB Islamic Bank'),
  _WithdrawalBank.pakistan('Meezan Bank'),
  _WithdrawalBank.pakistan('National Bank of Pakistan'),
  _WithdrawalBank.pakistan('Soneri Bank'),
  _WithdrawalBank.pakistan('Standard Chartered Pakistan'),
  _WithdrawalBank.pakistan('Sindh Bank'),
  _WithdrawalBank.pakistan('UBL'),
  _WithdrawalBank.pakistan('Zarai Taraqiati Bank'),
  _WithdrawalBank.pakistan('Easypaisa'),
  _WithdrawalBank.pakistan('JazzCash'),
  _WithdrawalBank.pakistan('NayaPay'),
  _WithdrawalBank.pakistan('SadaPay'),
  _WithdrawalBank.pakistan('UPaisa'),
  _WithdrawalBank.pakistan('Zindigi'),
  _WithdrawalBank.iran("Bank Eghtesad Novin", "بانک اقتصاد نوین"),
  _WithdrawalBank.iran("Bank Iran Zamin", "بانک ایران زمین"),
  _WithdrawalBank.iran("Bank Parsian", "بانک پارسیان"),
  _WithdrawalBank.iran("Bank Pasargad", "بانک پاسارگاد"),
  _WithdrawalBank.iran("Bank Tejarat", "بانک تجارت"),
  _WithdrawalBank.iran("Bank Tose'e Ta'avon", "بانک توسعه تعاون"),
  _WithdrawalBank.iran(
    "Export Development Bank of Iran",
    "بانک توسعه صادرات ایران",
  ),
  _WithdrawalBank.iran("Middle East Bank", "بانک خاورمیانه"),
  _WithdrawalBank.iran("Bank Day", "بانک دی"),
  _WithdrawalBank.iran("Bank Refah Kargaran", "بانک رفاه کارگران"),
  _WithdrawalBank.iran("Bank Saman", "بانک سامان"),
  _WithdrawalBank.iran("Bank Sarmayeh", "بانک سرمایه"),
  _WithdrawalBank.iran("Bank Sepah", "بانک سپه"),
  _WithdrawalBank.iran("Bank Sina", "بانک سینا"),
  _WithdrawalBank.iran("Shahr Bank", "بانک شهر"),
  _WithdrawalBank.iran("Bank Saderat Iran", "بانک صادرات ایران"),
  _WithdrawalBank.iran("Bank Sanat o Madan", "بانک صنعت و معدن"),
  _WithdrawalBank.iran("Bank Karafarin", "بانک کارآفرین"),
  _WithdrawalBank.iran("Bank Keshavarzi", "بانک کشاورزی"),
  _WithdrawalBank.iran("Bank Gardeshgari", "بانک گردشگری"),
  _WithdrawalBank.iran("Bank Maskan", "بانک مسکن"),
  _WithdrawalBank.iran("Bank Mellat", "بانک ملت"),
  _WithdrawalBank.iran("Bank Melli Iran", "بانک ملی ایران"),
  _WithdrawalBank.iran("Bank Mehr Iran", "بانک قرض‌الحسنه مهر ایران"),
  _WithdrawalBank.iran("Bank Resalat", "بانک قرض‌الحسنه رسالت"),
  _WithdrawalBank.iran("Post Bank of Iran", "پست بانک ایران"),
  _WithdrawalBank.iran("Melal Credit Institution", "مؤسسه اعتباری ملل"),
  _WithdrawalBank.iran('', null),
];
