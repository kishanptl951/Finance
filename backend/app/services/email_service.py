"""Email service for sending verification links."""
import smtplib
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart
from app.core.config import settings


def send_verification_email(to_email: str, token: str) -> bool:
    """Send an HTML email with a verification link.
    
    Returns True if sent successfully, False otherwise.
    """
    verification_url = f"{settings.APP_BASE_URL}/api/auth/verify-email?token={token}"
    
    html_body = f"""
    <!DOCTYPE html>
    <html>
    <head>
        <meta charset="utf-8">
        <style>
            body {{ font-family: 'Segoe UI', Arial, sans-serif; background: #0B0F19; color: #F8FAFC; margin: 0; padding: 0; }}
            .container {{ max-width: 560px; margin: 40px auto; background: #1E293B; border-radius: 24px; overflow: hidden; box-shadow: 0 8px 32px rgba(0,0,0,0.3); }}
            .header {{ background: linear-gradient(135deg, #172554, #1E3A8A); padding: 40px 32px; text-align: center; }}
            .header h1 {{ margin: 0; font-size: 28px; letter-spacing: 2px; color: #F8FAFC; }}
            .header p {{ margin: 8px 0 0; color: #94A3B8; font-size: 14px; }}
            .body {{ padding: 40px 32px; }}
            .body p {{ color: #CBD5E1; line-height: 1.7; font-size: 15px; }}
            .btn {{ display: inline-block; background: linear-gradient(135deg, #3B82F6, #6366F1); color: #FFFFFF !important; padding: 16px 40px; border-radius: 12px; text-decoration: none; font-weight: 700; font-size: 16px; margin: 24px 0; letter-spacing: 0.5px; }}
            .footer {{ padding: 24px 32px; text-align: center; border-top: 1px solid #334155; }}
            .footer p {{ color: #64748B; font-size: 12px; margin: 0; }}
        </style>
    </head>
    <body>
        <div class="container">
            <div class="header">
                <h1>💼 FINANCE MANAGER</h1>
                <p>Loan &amp; Fixed Deposit Portfolio Management</p>
            </div>
            <div class="body">
                <p>Hello,</p>
                <p>Thank you for registering with Finance Manager. Please verify your email address by clicking the button below:</p>
                <div style="text-align: center;">
                    <a href="{verification_url}" class="btn">✅ Verify My Email</a>
                </div>
                <p>This link will expire in <strong>24 hours</strong>.</p>
                <p>If you did not create an account, you can safely ignore this email.</p>
            </div>
            <div class="footer">
                <p>&copy; 2026 Finance Manager. All rights reserved.</p>
            </div>
        </div>
    </body>
    </html>
    """

    msg = MIMEMultipart("alternative")
    msg["Subject"] = "Verify your Finance Manager account"
    msg["From"] = settings.SMTP_FROM_EMAIL
    msg["To"] = to_email
    
    # Plain text fallback
    text_body = f"Verify your email by clicking: {verification_url}\nThis link expires in 24 hours."
    msg.attach(MIMEText(text_body, "plain"))
    msg.attach(MIMEText(html_body, "html"))

    try:
        with smtplib.SMTP(settings.SMTP_HOST, settings.SMTP_PORT) as server:
            server.starttls()
            server.login(settings.SMTP_USER, settings.SMTP_PASSWORD)
            server.send_message(msg)
        return True
    except Exception as e:
        print(f"[EMAIL ERROR] Failed to send verification email to {to_email}: {e}")
        return False

def send_email(to_email: str, subject: str, html_content: str) -> bool:
    """Send a generic HTML email."""
    msg = MIMEMultipart("alternative")
    msg["Subject"] = subject
    msg["From"] = settings.SMTP_FROM_EMAIL
    msg["To"] = to_email
    
    # Wrap in standard template
    full_html = f"""
    <!DOCTYPE html>
    <html>
    <head>
        <meta charset="utf-8">
        <style>
            body {{ font-family: 'Segoe UI', Arial, sans-serif; background: #0B0F19; color: #F8FAFC; margin: 0; padding: 0; }}
            .container {{ max-width: 560px; margin: 40px auto; background: #1E293B; border-radius: 24px; overflow: hidden; box-shadow: 0 8px 32px rgba(0,0,0,0.3); }}
            .header {{ background: linear-gradient(135deg, #172554, #1E3A8A); padding: 40px 32px; text-align: center; }}
            .header h1 {{ margin: 0; font-size: 28px; letter-spacing: 2px; color: #F8FAFC; }}
            .header p {{ margin: 8px 0 0; color: #94A3B8; font-size: 14px; }}
            .body {{ padding: 40px 32px; }}
            .body p {{ color: #CBD5E1; line-height: 1.7; font-size: 15px; }}
            .footer {{ padding: 24px 32px; text-align: center; border-top: 1px solid #334155; }}
            .footer p {{ color: #64748B; font-size: 12px; margin: 0; }}
        </style>
    </head>
    <body>
        <div class="container">
            <div class="header">
                <h1>💼 FINANCE MANAGER</h1>
            </div>
            <div class="body">
                {html_content}
            </div>
            <div class="footer">
                <p>&copy; 2026 Finance Manager. All rights reserved.</p>
            </div>
        </div>
    </body>
    </html>
    """
    
    msg.attach(MIMEText("Please view this email in an HTML-compatible client.", "plain"))
    msg.attach(MIMEText(full_html, "html"))

    try:
        with smtplib.SMTP(settings.SMTP_HOST, settings.SMTP_PORT) as server:
            server.starttls()
            server.login(settings.SMTP_USER, settings.SMTP_PASSWORD)
            server.send_message(msg)
        return True
    except Exception as e:
        print(f"[EMAIL ERROR] Failed to send email to {to_email}: {e}")
        return False
