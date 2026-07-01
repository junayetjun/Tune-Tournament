import base64
import os
from django.core.mail import EmailMultiAlternatives
from django.conf import settings

# -------------------------------------------------------------------
# Embed the logo as a base64 data URI so it works in any email client
# -------------------------------------------------------------------
_LOGO_PATH = os.path.join(
    os.path.dirname(__file__), 'static', 'users', 'images', 'logo.png'
)

def _logo_data_uri() -> str:
    try:
        with open(_LOGO_PATH, 'rb') as f:
            b64 = base64.b64encode(f.read()).decode()
        return f"data:image/png;base64,{b64}"
    except FileNotFoundError:
        return ''


# -------------------------------------------------------------------
# Shared HTML shell
# -------------------------------------------------------------------
def _wrap_html(body_content: str) -> str:
    logo_src = _logo_data_uri()
    logo_img = (
        f'<img src="{logo_src}" alt="Tune Tournament" style="height:56px;display:block;margin:0 auto 8px;" />'
        if logo_src else ''
    )

    return f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Tune Tournament</title>
</head>
<body style="margin:0;padding:0;background-color:#0d0d0d;font-family:'Segoe UI',Arial,sans-serif;">
  <table width="100%" cellpadding="0" cellspacing="0" style="background:#0d0d0d;padding:40px 0;">
    <tr>
      <td align="center">
        <table width="560" cellpadding="0" cellspacing="0"
               style="max-width:560px;width:100%;background:linear-gradient(160deg,#111518 0%,#0e1a16 100%);
                      border-radius:20px;overflow:hidden;
                      border:1px solid #1f2e29;">

          <!-- ── HEADER ── -->
          <tr>
            <td align="center"
                style="background:linear-gradient(135deg,#0d2a22 0%,#09201b 100%);
                       padding:36px 40px 28px;
                       border-bottom:1px solid #1a3028;">
              {logo_img}
              <p style="margin:0;font-size:11px;letter-spacing:3px;font-weight:700;
                         color:#5ce0c0;text-transform:uppercase;">Tune Tournament</p>
            </td>
          </tr>

          <!-- ── BODY ── -->
          <tr>
            <td style="padding:40px 44px;">
              {body_content}
            </td>
          </tr>

          <!-- ── FOOTER ── -->
          <tr>
            <td align="center"
                style="padding:24px 44px;border-top:1px solid #1a3028;">
              <p style="margin:0;font-size:12px;color:#3a5048;line-height:1.6;">
                This is an automated message from Tune Tournament.<br/>
                If you didn't request this, you can safely ignore this email.
              </p>
              <p style="margin:12px 0 0;font-size:11px;color:#2a3d37;">
                &copy; 2025 Tune Tournament. All rights reserved.
              </p>
            </td>
          </tr>

        </table>
      </td>
    </tr>
  </table>
</body>
</html>"""


# -------------------------------------------------------------------
# OTP box renderer  (6 individual digit tiles)
# -------------------------------------------------------------------
def _otp_tiles(otp: str) -> str:
    tiles = ''.join(
        f'<td style="width:44px;height:52px;background:#0d2a22;border:1.5px solid #2ae8a8;'
        f'border-radius:10px;text-align:center;vertical-align:middle;'
        f'font-size:26px;font-weight:700;color:#2ae8a8;letter-spacing:0;'
        f'font-family:\'Courier New\',monospace;">{ch}</td>'
        f'<td style="width:6px;"></td>'
        for ch in otp
    )
    return f"""
    <table cellpadding="0" cellspacing="0" style="margin:0 auto;">
      <tr>{tiles}</tr>
    </table>"""


# -------------------------------------------------------------------
# Public helpers
# -------------------------------------------------------------------
def send_registration_otp(to_email: str, otp: str, first_name: str = '') -> None:
    greeting = f"Hi {first_name}," if first_name else "Hi there,"
    body = f"""
      <h2 style="margin:0 0 8px;color:#e8f5f0;font-size:24px;font-weight:700;">
        Verify your account
      </h2>
      <p style="margin:0 0 28px;color:#7aa89a;font-size:15px;line-height:1.6;">
        {greeting} thanks for joining Tune Tournament!<br/>
        Use the OTP below to complete your registration.
      </p>

      {_otp_tiles(otp)}

      <p style="margin:24px 0 0;text-align:center;font-size:13px;color:#4a7060;">
        &#9200;&nbsp; This code expires in <strong style="color:#7aa89a;">10 minutes</strong>.
      </p>

      <div style="margin:32px 0 0;padding:18px 20px;background:#091a15;border-left:3px solid #2ae8a8;border-radius:8px;">
        <p style="margin:0;font-size:13px;color:#5a8070;line-height:1.6;">
          If you didn't create a Tune Tournament account, you can safely ignore this email.
          No account will be created without verification.
        </p>
      </div>
    """
    _send(
        to_email=to_email,
        subject='Verify your Tune Tournament account',
        plain=f'Your Tune Tournament verification OTP is: {otp}\n\nExpires in 10 minutes.',
        html=_wrap_html(body),
    )


def send_forgot_password_otp(to_email: str, otp: str, first_name: str = '') -> None:
    greeting = f"Hi {first_name}," if first_name else "Hi there,"
    body = f"""
      <h2 style="margin:0 0 8px;color:#e8f5f0;font-size:24px;font-weight:700;">
        Reset your password
      </h2>
      <p style="margin:0 0 28px;color:#7aa89a;font-size:15px;line-height:1.6;">
        {greeting} we received a request to reset your Tune Tournament password.<br/>
        Enter the OTP below to proceed.
      </p>

      {_otp_tiles(otp)}

      <p style="margin:24px 0 0;text-align:center;font-size:13px;color:#4a7060;">
        &#9200;&nbsp; This code expires in <strong style="color:#7aa89a;">10 minutes</strong>.
      </p>

      <div style="margin:32px 0 0;padding:18px 20px;background:#1a0d0d;border-left:3px solid #e05c5c;border-radius:8px;">
        <p style="margin:0;font-size:13px;color:#8a5050;line-height:1.6;">
          &#9888;&nbsp; If you didn't request a password reset, please ignore this email.
          Your password will remain unchanged.
        </p>
      </div>
    """
    _send(
        to_email=to_email,
        subject='Tune Tournament — Password Reset OTP',
        plain=f'Your Tune Tournament password reset OTP is: {otp}\n\nExpires in 10 minutes.',
        html=_wrap_html(body),
    )


def _send(to_email: str, subject: str, plain: str, html: str) -> None:
    msg = EmailMultiAlternatives(
        subject=subject,
        body=plain,
        from_email=settings.DEFAULT_FROM_EMAIL,
        to=[to_email],
    )
    msg.attach_alternative(html, 'text/html')
    msg.send()
