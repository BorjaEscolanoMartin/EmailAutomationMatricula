*** Settings ***
Library    RPA.Email.ImapSmtp

*** Variables ***
${IMAP_SERVER}    127.0.0.1
${IMAP_PORT}      2993
${USER}           secretaria@iessequeros.com
${PASS}           password123

*** Tasks ***
Leer INBOX (IMAPS)
    Authorize IMAP    ${USER}    ${PASS}    ${IMAP_SERVER}    ${IMAP_PORT}
    ${msgs}=    List Messages    INBOX
    ${count}=   Get Length    ${msgs}
    Log To Console    Mensajes en INBOX: ${count}