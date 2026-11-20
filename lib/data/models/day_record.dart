import '../../core/crypto/aes_gcm.dart';

/// SQLite `days` tablosundaki şifreli gün kaydı.
///
/// v120 `encrypted_days_v2` kaydıyla aynı alanları taşır:
/// `{version: 2, provider, iv, data}`. `dateKey` Flutter tarafında eklenir.
class DayRecord {
  final String dateKey;
  final int version;
  final String provider;
  final String iv;
  final String data;

  const DayRecord({
    required this.dateKey,
    required this.version,
    required this.provider,
    required this.iv,
    required this.data,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': version,
        'provider': provider,
        'iv': iv,
        'data': data,
      };

  factory DayRecord.fromJson(String dateKey, Map<String, dynamic> json) {
    return DayRecord(
      dateKey: dateKey,
      version: (json['version'] as num?)?.toInt() ?? 2,
      provider: (json['provider'] as String?) ?? '',
      iv: (json['iv'] as String?) ?? '',
      data: (json['data'] as String?) ?? '',
    );
  }

  SealedDay get sealed => SealedDay(
        version: version,
        provider: provider,
        iv: iv,
        data: data,
      );

  static DayRecord fromSealed(String dateKey, SealedDay sealed) {
    return DayRecord(
      dateKey: dateKey,
      version: sealed.version,
      provider: sealed.provider,
      iv: sealed.iv,
      data: sealed.data,
    );
  }

  @override
  String toString() => 'DayRecord($dateKey, v$version, $provider)';
}
