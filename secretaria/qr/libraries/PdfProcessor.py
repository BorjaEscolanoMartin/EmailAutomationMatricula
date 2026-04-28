from robot.api.deco import keyword, library
import fitz  # PyMuPDF
import os
from pyzbar.pyzbar import decode
from PIL import Image
import json

@library
class PdfProcessor:

    @keyword("Read Qr From Image")
    def read_qr_from_image(self, image_path):
        img = Image.open(image_path)
        result = decode(img)

        if not result:
            return None

        raw_bytes = result[0].data
        raw = self._fix_zbar_encoding(raw_bytes)

        try:
            return json.loads(raw)
        except Exception:
            return {"qr_raw": raw}

    @staticmethod
    def _fix_zbar_encoding(raw_bytes):
        # zbar entrega los bytes del QR reinterpretados desde Shift-JIS a UTF-8
        # cuando el QR no declara ECI. Si el contenido era UTF-8, hay que
        # deshacer ese paso: utf-8 → shift_jis → utf-8.
        try:
            text = raw_bytes.decode("utf-8")
        except UnicodeDecodeError:
            return raw_bytes.decode("utf-8", errors="replace")
        try:
            return text.encode("shift_jis").decode("utf-8")
        except (UnicodeEncodeError, UnicodeDecodeError):
            return text

    @keyword("Extract Images From Pdf")
    def extract_images_from_pdf(self, pdf_path, output_folder):
        doc = fitz.open(pdf_path)
        saved = []

        for page_index in range(len(doc)):
            for img_index, img in enumerate(doc.get_page_images(page_index)):
                xref = img[0]
                pix = fitz.Pixmap(doc, xref)

                filename = os.path.join(
                    output_folder, f"page{page_index+1}_img{img_index+1}.png"
                )

                if pix.n < 5:
                    pix.save(filename)
                else:
                    pix1 = fitz.Pixmap(fitz.csRGB, pix)
                    pix1.save(filename)
                    pix1 = None

                pix = None
                saved.append(filename)

        return saved
