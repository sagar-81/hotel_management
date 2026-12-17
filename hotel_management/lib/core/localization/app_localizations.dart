import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hotel_management/core/constants/app_constants.dart';

/// Supported languages: English (default), Hindi, and Marathi.
class AppLocalizations {
  AppLocalizations(this.locale);

  final Locale locale;

  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale('hi'),
    Locale('mr'),
  ];

  static const Map<String, String> languageNames = {
    'en': 'English',
    'hi': 'हिन्दी',
    'mr': 'मराठी',
  };

  static const Map<String, String> shortLabels = {
    'en': 'EN',
    'hi': 'हिं',
    'mr': 'मरा',
  };

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        AppLocalizations(const Locale('en'));
  }

  String tr(String key) {
    if (key == 'app_name') return AppConstants.appName;
    final lang = locale.languageCode;
    return _localizedValues[lang]?[key] ??
        _localizedValues['en']?[key] ??
        key;
  }

  static const Map<String, Map<String, String>> _localizedValues = {
    'en': {
      'sign_in': 'Sign In',
      'sign_out': 'Sign Out',
      'customer': 'Customer',
      'vendor': 'Vendor',
      'admin': 'Admin',
      'email': 'Email',
      'password': 'Password',
      'forgot_password': 'Forgot password?',
      'create_account': 'Create account',
      'customer_sign_in': 'Customer Sign In',
      'vendor_sign_in': 'Hotel Vendor Sign In',
      'admin_sign_in': 'Super Admin Sign In',
      'scan_table_qr': 'Scan Table QR to Order',
      'scan_qr_subtitle':
          'Scan your table QR code to open that hotel\'s Starter & Lunch menu directly.',
      'open_menu': 'Open Menu',
      'scanned_history': 'Your Scanned Hotel History',
      'all_orders': 'All Orders',
      'no_login_needed': 'No Login Needed',
      'all': 'All',
      'starter': 'Starter',
      'lunch_main': 'Lunch / Main',
      'add': 'Add',
      'your_name': 'Your Name',
      'mobile_number': 'Mobile Number',
      'kitchen_notes': 'Kitchen Notes (optional)',
      'place_order': 'Place Order Now',
      'pay_from_mobile': 'Pay from Mobile',
      'pay_now': 'Pay Now',
      'past_orders_hotel': 'Past Orders at This Hotel',
      'paid': 'PAID',
      'unpaid': 'UNPAID',
      'ai_voice_alert': 'AI Voice Alert',
      'auto_print_kot': 'Auto-Print KOT',
      'test_ai_voice': 'Test AI Voice',
      'printer_setup': 'Kitchen Printer Setup',
      'print_kot': 'Print KOT',
      'direct_thermal_print': 'Direct Thermal Print',
      'add_dish': 'Add Dish',
      'add_category': 'Add Category',
      'dashboard': 'Dashboard',
      'menu': 'Menu',
      'tables_qr': 'Tables & QR',
      'orders': 'Orders',
      'payments': 'Payments',
      'reports': 'Reports',
      'settings': 'Settings',
      'support': 'Support & Policies',
      'alerts': 'Alerts',
      'table_earnings': 'Table Earnings',
      'hotels': 'Hotels',
      'payments_plans': 'Payments & Plans',
      'audit_logs': 'Audit Logs',
      'support_chat': 'Support & Chat',
      'home': 'Home',
      'cart': 'Cart',
      'profile': 'Profile',
      'help_support': 'Help & Support',
      'language': 'Language',
    },
    'hi': {
      'sign_in': 'साइन इन करें',
      'sign_out': 'साइन आउट',
      'customer': 'ग्राहक',
      'vendor': 'होटल वेंडर',
      'admin': 'एडमिन',
      'email': 'ईमेल',
      'password': 'पासवर्ड',
      'forgot_password': 'पासवर्ड भूल गए?',
      'create_account': 'नया खाता बनाएं',
      'customer_sign_in': 'ग्राहक साइन इन',
      'vendor_sign_in': 'होटल वेंडर साइन इन',
      'admin_sign_in': 'सुपर एडमिन साइन इन',
      'scan_table_qr': 'ऑर्डर करने के लिए टेबल QR स्कैन करें',
      'scan_qr_subtitle':
          'होटल का स्टार्टर और लंच मेनू देखने के लिए अपना टेबल QR कोड स्कैन करें।',
      'open_menu': 'मेनू खोलें',
      'scanned_history': 'आपका स्कैन किया हुआ होटल इतिहास',
      'all_orders': 'सभी ऑर्डर',
      'no_login_needed': 'लॉगिन की आवश्यकता नहीं',
      'all': 'सभी',
      'starter': 'स्टार्टर',
      'lunch_main': 'लंच / मुख्य भोजन',
      'add': 'जोड़ें',
      'your_name': 'आपका नाम',
      'mobile_number': 'मोबाइल नंबर',
      'kitchen_notes': 'रसोई के लिए नोट्स (वैकल्पिक)',
      'place_order': 'अभी ऑर्डर करें',
      'pay_from_mobile': 'मोबाइल से भुगतान करें',
      'pay_now': 'अभी भुगतान करें',
      'past_orders_hotel': 'इस होटल के पिछले ऑर्डर',
      'paid': 'भुगतान पूर्ण',
      'unpaid': 'भुगतान बाकी',
      'ai_voice_alert': 'AI वॉइस अलर्ट',
      'auto_print_kot': 'ऑटो-प्रिंट KOT',
      'test_ai_voice': 'AI वॉइस टेस्ट करें',
      'printer_setup': 'किचन प्रिंटर सेटअप',
      'print_kot': 'KOT प्रिंट करें',
      'direct_thermal_print': 'डायरेक्ट थर्मल प्रिंट',
      'add_dish': 'डिश जोड़ें',
      'add_category': 'कैटेगरी जोड़ें',
      'dashboard': 'डैशबोर्ड',
      'menu': 'मेनू',
      'tables_qr': 'टेबल और QR',
      'orders': 'ऑर्डर',
      'payments': 'भुगतान',
      'reports': 'रिपोर्ट्स',
      'settings': 'सेटिंग्स',
      'support': 'सहायता और नीतियां',
      'alerts': 'अलर्ट',
      'table_earnings': 'टेबल कमाई',
      'hotels': 'होटल्स',
      'payments_plans': 'भुगतान और प्लान्स',
      'audit_logs': 'ऑडिट लॉग्स',
      'support_chat': 'सहायता और चैट',
      'home': 'होम',
      'cart': 'कार्ट',
      'profile': 'प्रोफाइल',
      'help_support': 'मदद और सहायता',
      'language': 'भाषा',
    },
    'mr': {
      'sign_in': 'साइन इन करा',
      'sign_out': 'साइन आउट',
      'customer': 'ग्राहक',
      'vendor': 'हॉटेल व्हेंडर',
      'admin': 'अॅडमिन',
      'email': 'ईमेल',
      'password': 'पासवर्ड',
      'forgot_password': 'पासवर्ड विसरलात?',
      'create_account': 'नवीन खाते तयार करा',
      'customer_sign_in': 'ग्राहक साइन इन',
      'vendor_sign_in': 'हॉटेल व्हेंडर साइन इन',
      'admin_sign_in': 'सुपर अॅडमिन साइन इन',
      'scan_table_qr': 'ऑर्डरसाठी टेबल QR स्कॅन करा',
      'scan_qr_subtitle':
          'हॉटेलचा स्टार्टर आणि लंच मेनू पाहण्यासाठी तुमचा टेबल QR कोड स्कॅन करा.',
      'open_menu': 'मेनू उघडा',
      'scanned_history': 'तुमचा स्कॅन केलेला हॉटेल इतिहास',
      'all_orders': 'सर्व ऑर्डर्स',
      'no_login_needed': 'लॉगिनची गरज नाही',
      'all': 'सर्व',
      'starter': 'स्टार्टर',
      'lunch_main': 'लंच / मुख्य जेवण',
      'add': 'जोडा',
      'your_name': 'तुमचे नाव',
      'mobile_number': 'मोबाईल नंबर',
      'kitchen_notes': 'किचनसाठी सूचना (ऐच्छिक)',
      'place_order': 'आता ऑर्डर करा',
      'pay_from_mobile': 'मोबाईलवरून पैसे भरा',
      'pay_now': 'आता पैसे भरा',
      'past_orders_hotel': 'या हॉटेलमधील मागील ऑर्डर्स',
      'paid': 'पैसे भरले',
      'unpaid': 'पैसे बाकी',
      'ai_voice_alert': 'AI व्हॉइस अलर्ट',
      'auto_print_kot': 'ऑटो-प्रिंट KOT',
      'test_ai_voice': 'AI व्हॉइस तपासा',
      'printer_setup': 'किचन प्रिंटर सेटअप',
      'print_kot': 'KOT प्रिंट करा',
      'direct_thermal_print': 'थेट थर्मल प्रिंट',
      'add_dish': 'पदार्थ जोडा',
      'add_category': 'कॅटेगरी जोडा',
      'dashboard': 'डॅशबोर्ड',
      'menu': 'मेनू',
      'tables_qr': 'टेबल आणि QR',
      'orders': 'ऑर्डर्स',
      'payments': 'पेमेंट्स',
      'reports': 'रिपोर्ट्स',
      'settings': 'सेटिंग्ज',
      'support': 'मदत आणि धोरणे',
      'alerts': 'अलर्ट्स',
      'table_earnings': 'टेबल कमाई',
      'hotels': 'हॉटेल्स',
      'payments_plans': 'पेमेंट्स आणि प्लॅन्स',
      'audit_logs': 'ऑडिट लॉग्स',
      'support_chat': 'मदत आणि चॅट',
      'home': 'होम',
      'cart': 'कार्ट',
      'profile': 'प्रोफाइल',
      'help_support': 'मदत आणि सपोर्ट',
      'language': 'भाषा',
    },
  };
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      ['en', 'hi', 'mr'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture<AppLocalizations>(AppLocalizations(locale));

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

extension AppLocalizationsX on BuildContext {
  String tr(String key) => AppLocalizations.of(this).tr(key);
}
