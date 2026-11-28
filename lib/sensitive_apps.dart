/// Local, hardcoded list of banking / payment apps. While one of these
/// is in the foreground on the assisted device, frame sending pauses
/// automatically (both sides show “敏感应用已暂停共享”). The list is
/// deliberately small and only contains mainstream apps; it is a safety
/// net on top of the system's own FLAG_SECURE black-screen behaviour,
/// not an exhaustive catalogue.
class SensitiveApps {
  static const Set<String> packages = <String>{
    'com.eg.android.AlipayGphone', // 支付宝
    'com.unionpay', // 云闪付
    'com.icbc', // 工商银行
    'com.chinamworld.main', // 建设银行
    'com.cmbchina.ccd.pluto.cmbActivity', // 招商银行
    'com.bankcomm.Bankcomm', // 交通银行
    'com.psbc.mobilebank', // 邮储银行
    'com.boc.bocsoft.mobilebank', // 中国银行
  };

  static bool isSensitive(String? packageName) =>
      packageName != null && packages.contains(packageName);
}
