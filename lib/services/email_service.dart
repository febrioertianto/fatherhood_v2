import 'package:flutter/foundation.dart';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';

class EmailService {
  static const String _adminEmail = 'fatherhoodofficial24@gmail.com';
  static const String _adminPass = 'TangerangSelatan24!';

  /// Sends the 4-digit Free Space OTP to parent's registered email
  static Future<bool> sendFreeSpaceOtp({
    required String recipientEmail,
    required String parentName,
    required String childName,
    required String otpCode,
  }) async {
    try {
      debugPrint('[Fatherhood Email] Preparing OTP email to $recipientEmail...');

      final smtpServer = gmail(_adminEmail, _adminPass);

      final message = Message()
        ..from = const Address(_adminEmail, 'Fatherhood MDM (F_E_W Production)')
        ..recipients.add(recipientEmail)
        ..subject = '🔐 [Fatherhood] Kode Free Space Akses untuk $childName ($otpCode)'
        ..html = '''
<!DOCTYPE html>
<html>
<head>
  <style>
    body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #f8fafc; margin: 0; padding: 20px; }
    .card { max-width: 500px; margin: 0 auto; background: #ffffff; border-radius: 16px; padding: 32px; box-shadow: 0 4px 12px rgba(0,0,0,0.08); border-top: 6px solid #4F46E5; }
    .title { color: #1e293b; font-size: 24px; font-weight: bold; margin-bottom: 4px; }
    .slogan { color: #6366f1; font-size: 14px; font-weight: 600; text-transform: uppercase; margin-bottom: 24px; }
    .greeting { color: #334155; font-size: 16px; line-height: 1.5; }
    .otp-box { background: #eef2ff; border: 2px dashed #6366f1; border-radius: 12px; text-align: center; padding: 20px; margin: 24px 0; }
    .otp-code { font-size: 38px; font-weight: 800; letter-spacing: 8px; color: #4338ca; }
    .notice { background: #fef3c7; border-left: 4px solid #f59e0b; padding: 12px 16px; border-radius: 8px; font-size: 14px; color: #92400e; margin-bottom: 24px; }
    .footer { font-size: 12px; color: #94a3b8; text-align: center; border-top: 1px solid #e2e8f0; padding-top: 16px; margin-top: 24px; }
  </style>
</head>
<body>
  <div class="card">
    <div class="title">Fatherhood</div>
    <div class="slogan">Quiz First, Play More</div>
    <p class="greeting">Halo <strong>$parentName</strong>,</p>
    <p class="greeting">Anak Anda, <strong>$childName</strong>, baru saja meminta <strong>Free Space Akses</strong> (Bypass Quiz) pada devicenya.</p>
    
    <div class="otp-box">
      <div style="font-size: 13px; color: #6366f1; margin-bottom: 8px; font-weight: 600;">KODE RAHASIA FREE SPACE (4 DIGIT):</div>
      <div class="otp-code">$otpCode</div>
    </div>

    <div class="notice">
      ⏳ <strong>PENTING:</strong> Kode ini hanya berlaku selama <strong>2 MENIT</strong>.<br>
      Silakan buka aplikasi Fatherhood pada role Orang Tua, tentukan durasi bypass (menit), dan sah-kan permohonan ini agar anak dapat membuka akses.
    </div>

    <p style="font-size: 14px; color: #64748b;">
      Langkah selanjutnya:<br>
      1. Buka menu <em>Free Space Approval</em> di akun Orang Tua Anda.<br>
      2. Masukkan kode 4 digit di atas dan tentukan durasi tambahan bermain.<br>
      3. Berikan izin agar anak Anda dapat memasukkan kode tersebut pada devicenya.
    </p>

    <div class="footer">
      Dikirim secara otomatis oleh <strong>Fatherhood App</strong> &bull; Production by <strong>F_E_W Production</strong><br>
      Jika Anda tidak mengenali permintaan ini, Anda dapat mengabaikan email ini.
    </div>
  </div>
</body>
</html>
'''
        ..text = '''
Fatherhood - Quiz First, Play More
Permintaan Free Space Akses untuk $childName

Halo $parentName,
Anak Anda $childName meminta Free Space Akses pada devicenya.
Kode OTP (4 Digit): $otpCode

Perhatian: Kode ini berlaku selama 2 Menit.
Buka aplikasi Fatherhood di role Orang Tua untuk menentukan durasi bypass dan mengesahkan kode ini.

F_E_W Production
''';

      final sendReport = await send(message, smtpServer);
      debugPrint('[Fatherhood Email] Email sent successfully: ${sendReport.toString()}');
      return true;
    } catch (e) {
      debugPrint('[Fatherhood Email Error] Could not send email via SMTP: $e');
      // Return false but app will also show OTP directly in parent portal
      return false;
    }
  }
}
