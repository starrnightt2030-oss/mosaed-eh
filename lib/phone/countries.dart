import 'package:phone_numbers_parser/phone_numbers_parser.dart';

const _names = {
  'EG': 'مصر', 'SA': 'السعودية', 'AE': 'الإمارات', 'KW': 'الكويت',
  'QA': 'قطر', 'BH': 'البحرين', 'OM': 'عُمان', 'YE': 'اليمن',
  'IQ': 'العراق', 'SY': 'سوريا', 'LB': 'لبنان', 'JO': 'الأردن',
  'PS': 'فلسطين', 'IL': 'كود 972', 'SD': 'السودان', 'SS': 'جنوب السودان',
  'LY': 'ليبيا', 'TN': 'تونس', 'DZ': 'الجزائر', 'MA': 'المغرب',
  'MR': 'موريتانيا', 'SO': 'الصومال', 'DJ': 'جيبوتي', 'KM': 'جزر القمر',
  'TR': 'تركيا', 'DE': 'ألمانيا', 'FR': 'فرنسا', 'ES': 'إسبانيا',
  'IT': 'إيطاليا', 'GB': 'بريطانيا', 'NL': 'هولندا', 'BE': 'بلجيكا',
  'SE': 'السويد', 'NO': 'النرويج', 'DK': 'الدنمارك', 'AT': 'النمسا',
  'CH': 'سويسرا', 'GR': 'اليونان', 'US': 'أمريكا', 'CA': 'كندا',
  'AU': 'أستراليا', 'IN': 'الهند', 'PK': 'باكستان', 'BD': 'بنجلاديش',
  'ID': 'إندونيسيا', 'MY': 'ماليزيا', 'NG': 'نيجيريا', 'TD': 'تشاد',
  'ET': 'إثيوبيا', 'ER': 'إريتريا', 'RU': 'روسيا', 'CN': 'الصين',
};

String countryName(String? iso) => iso == null ? 'غير معروف' : _names[iso] ?? iso;

/// Countries offered as the default for numbers written without a code.
List<IsoCode> get defaultCountryChoices => [
      for (final k in _names.keys)
        if (k != 'IL') IsoCode.values.byName(k),
    ];
