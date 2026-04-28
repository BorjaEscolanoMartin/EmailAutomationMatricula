from robot.api.deco import keyword, library
import smtplib
from email.mime.text import MIMEText

@library
class SmtpSender:

    @keyword("Send Auth Email")
    def send_auth_email(self, host, port, username, password, sender, recipient, subject, body):
        msg = MIMEText(body, _charset="utf-8")
        msg["From"] = sender
        msg["To"] = recipient
        msg["Subject"] = subject

        with smtplib.SMTP(host, int(port), timeout=30) as smtp:
            smtp.ehlo()
            try:
                smtp.starttls()
                smtp.ehlo()
            except Exception:
                pass

            smtp.login(username, password)
            smtp.sendmail(sender, [recipient], msg.as_string())
