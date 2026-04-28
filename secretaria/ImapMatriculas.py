import imaplib
import email
from email.header import decode_header
import os
import re
from datetime import datetime


class ImapMatriculas:

    def __init__(
        self,
        host="localhost",
        port=2143,
        username="",
        password="",
        out_dir="./salida",
        pdf_dir="./salida/pdf",
        msg_dir="./salida/mensajes",
        inbox="INBOX",
        target_folder="matriculas",
    ):
        self.host = host
        self.port = int(port)
        self.username = username
        self.password = password
        self.out_dir = out_dir
        self.pdf_dir = pdf_dir
        self.msg_dir = msg_dir
        self.inbox = inbox
        self.target_folder = target_folder
        self.conn = None

    def _ensure_dirs(self):
        os.makedirs(self.out_dir, exist_ok=True)
        os.makedirs(self.pdf_dir, exist_ok=True)
        os.makedirs(self.msg_dir, exist_ok=True)

    def _connect(self):
        self.conn = imaplib.IMAP4(self.host, self.port)
        self.conn.login(self.username, self.password)

    def _decode_subject(self, raw_subject):
        if raw_subject is None:
            return ""
        parts = decode_header(raw_subject)
        decoded = ""
        for p, enc in parts:
            if isinstance(p, bytes):
                decoded += p.decode(enc or "utf-8", errors="replace")
            else:
                decoded += p
        return decoded

    def _ensure_folder(self):
        typ, data = self.conn.list()
        if typ != "OK":
            return
        existing = []
        for line in data:
            if not line:
                continue
            s = line.decode(errors="ignore")
            m = re.findall(r'"([^"]+)"\s*$', s)
            if m:
                existing.append(m[-1])
            else:
                existing.append(s.split()[-1])
        if self.target_folder not in existing:
            self.conn.create(self.target_folder)

    def _is_pdf_attachment(self, part) -> bool:
        filename = part.get_filename()
        if not filename:
            return False
        fname = self._decode_subject(filename).strip()
        return fname.lower().endswith(".pdf")

    def _extract_nia_from_filename(self, filename: str) -> str:
        # "5678B.pdf" -> "5678B"
        nia = re.sub(r"\.pdf$", "", filename, flags=re.IGNORECASE).strip()
        return nia

    def fetch_unseen_matriculas(self, subject_regex=r"matr[ií]cula", use_unseen=False):
        self._ensure_dirs()
        self._connect()

        self.conn.select(self.inbox)
        self._ensure_folder()

        criteria = "UNSEEN" if use_unseen else "ALL"
        typ, data = self.conn.search(None, criteria)
        if typ != "OK":
            self.conn.logout()
            return []

        ids = data[0].split()
        saved_pdfs = []
        today = datetime.now().strftime("%Y%m%d")

        to_delete = []

        for msg_id in ids:
            typ, msg_data = self.conn.fetch(msg_id, "(RFC822)")
            if typ != "OK" or not msg_data or not msg_data[0]:
                continue

            raw_bytes = msg_data[0][1]
            msg = email.message_from_bytes(raw_bytes)

            subject = self._decode_subject(msg.get("Subject"))
            subj_low = subject.lower()

            if not re.search(subject_regex, subj_low):
                continue

            pdf_saved_path = None
            nia = None

            for part in msg.walk():
                if not self._is_pdf_attachment(part):
                    continue

                filename_decoded = self._decode_subject(part.get_filename()).strip()
                nia = self._extract_nia_from_filename(filename_decoded)
                if not nia:
                    continue

                payload = part.get_payload(decode=True)
                if not payload:
                    continue

                final_pdf = os.path.join(self.pdf_dir, f"{nia}_{today}.pdf")
                with open(final_pdf, "wb") as f:
                    f.write(payload)

                pdf_saved_path = final_pdf
                break

            if not pdf_saved_path:
                continue

            eml_prefix = f"{nia}_{today}_"
            eml_name = os.path.join(self.msg_dir, f"{eml_prefix}{msg_id.decode()}.eml")
            with open(eml_name, "wb") as f:
                f.write(raw_bytes)

            self.conn.copy(msg_id, self.target_folder)
            self.conn.store(msg_id, "+FLAGS", "\\Deleted")
            to_delete.append(msg_id)

            saved_pdfs.append(pdf_saved_path)

        if to_delete:
            self.conn.expunge()

        self.conn.logout()
        return saved_pdfs

    def debug_mailboxes(self):
        out = []
        self._connect()

        typ, boxes = self.conn.list()
        out.append(f"[DEBUG] LIST mailboxes typ: {typ}")
        if boxes:
            for b in boxes:
                try:
                    out.append("  - " + b.decode(errors="ignore"))
                except Exception:
                    out.append("  - " + str(b))

        def count(folder):
            self.conn.select(folder)
            typ_all, data_all = self.conn.search(None, "ALL")
            typ_unseen, data_unseen = self.conn.search(None, "UNSEEN")
            all_count = len(data_all[0].split()) if typ_all == "OK" and data_all and data_all[0] else 0
            unseen_count = len(data_unseen[0].split()) if typ_unseen == "OK" and data_unseen and data_unseen[0] else 0
            out.append(f"[DEBUG] {folder}: ALL={all_count} UNSEEN={unseen_count}")

        count(self.inbox)

        try:
            count(self.target_folder)
        except Exception as e:
            out.append(f"[DEBUG] No puedo seleccionar target_folder '{self.target_folder}': {e}")

        self.conn.logout()
        return "\n".join(out)

    def debug_inbox_messages(self, limit=10):
        out = []
        self._connect()
        self.conn.select(self.inbox)

        typ, data = self.conn.search(None, "ALL")
        if typ != "OK":
            self.conn.logout()
            return "[DEBUG] search ALL failed"

        ids = data[0].split()
        out.append(f"[DEBUG] INBOX ALL messages: {len(ids)}")

        ids = ids[-int(limit):]

        for msg_id in ids:
            typ, msg_data = self.conn.fetch(msg_id, "(RFC822)")
            if typ != "OK" or not msg_data or not msg_data[0]:
                continue

            raw_bytes = msg_data[0][1]
            msg = email.message_from_bytes(raw_bytes)

            subject = self._decode_subject(msg.get("Subject"))
            out.append("")
            out.append(f"[DEBUG] msg_id={msg_id.decode(errors='ignore')} subject={subject}")

            found_any = False
            for part in msg.walk():
                ctype = part.get_content_type()
                disp = (part.get("Content-Disposition") or "").lower()
                fname = part.get_filename()
                fname_dec = self._decode_subject(fname) if fname else ""
                if fname or "pdf" in ctype or "attachment" in disp or "inline" in disp:
                    found_any = True
                    out.append(f"  - ctype={ctype} disp={disp} filename={fname_dec}")

            if not found_any:
                out.append("  - (no parts with filename/attachment/pdf detected)")

        self.conn.logout()
        return "\n".join(out)

    def debug_scan_folders(self):
        folders = ["INBOX", "Junk", "Trash", "Sent", "Drafts", "matriculas"]
        out = []
        self._connect()

        for f in folders:
            try:
                self.conn.select(f)
            except Exception as e:
                out.append(f"[DEBUG] {f}: cannot select ({e})")
                continue

            typ, data = self.conn.search(None, "ALL")
            ids = data[0].split() if typ == "OK" and data and data[0] else []
            out.append(f"[DEBUG] {f}: ALL={len(ids)}")
            if ids:
                last = ids[-1]
                typ2, msg_data = self.conn.fetch(last, "(RFC822)")
                if typ2 == "OK" and msg_data and msg_data[0]:
                    raw_bytes = msg_data[0][1]
                    msg = email.message_from_bytes(raw_bytes)
                    subj = self._decode_subject(msg.get("Subject"))
                    out.append(f"  - last subject: {subj}")

                    pdf_ct = 0
                    for part in msg.walk():
                        if self._is_pdf_attachment(part):
                            pdf_ct += 1
                    out.append(f"  - last pdf parts (by filename): {pdf_ct}")

        self.conn.logout()
        return "\n".join(out)

    def debug_last_message_parts(self, folder="INBOX"):
        self._connect()
        self.conn.select(folder)

        typ, data = self.conn.search(None, "ALL")
        ids = data[0].split() if typ == "OK" and data and data[0] else []
        if not ids:
            self.conn.logout()
            return "[DEBUG] No messages"

        last = ids[-1]
        typ2, msg_data = self.conn.fetch(last, "(RFC822)")
        raw_bytes = msg_data[0][1]
        msg = email.message_from_bytes(raw_bytes)

        out = []
        out.append(f"[DEBUG] subject={self._decode_subject(msg.get('Subject'))}")

        i = 0
        for part in msg.walk():
            i += 1
            ctype = part.get_content_type()
            disp = part.get("Content-Disposition", "")
            fname = part.get_filename()
            out.append(f"  [{i}] ctype={ctype} disp={disp} filename={fname}")

        self.conn.logout()
        return "\n".join(out)
