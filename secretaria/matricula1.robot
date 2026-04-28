*** Settings ***
Library    ImapMatriculas.py    host=localhost    port=2143
...    username=secretaria@iessequeros.com    password=secretaria123
...    out_dir=./salida    pdf_dir=./salida/pdf    msg_dir=./salida/mensajes
...    inbox=INBOX    target_folder=matriculas

*** Tasks ***
4.2.1 - Analizar correos y preparar PDFs
    ${pdfs}=    Fetch Unseen Matriculas
    Log To Console    PDFs listos: ${pdfs}
