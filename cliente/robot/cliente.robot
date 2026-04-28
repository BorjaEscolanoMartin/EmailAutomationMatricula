*** Settings ***
Library    SeleniumLibrary
Library    RPA.Excel.Files
Library    RPA.Tables
Library    RPA.FileSystem
Library    OperatingSystem
Library    ChromeDownloads.py
Library    RPA.Email.ImapSmtp    smtp_server=localhost    smtp_port=1587    imap_server=localhost    imap_port=1993

Suite Setup     Open Browser To Web
Suite Teardown  Close Browser

*** Variables ***
${URL}          http://localhost:5000

${EXCEL}        ../entrada/datos.xlsx
${OUTPUT_DIR}   ../salida
${IMG_DIR}      ../entrada/imagenes_alumnos

${PASSWORD}     password123
${TO}           secretaria@iessequeros.com


*** Tasks ***
Generar PDFs de matrícula y enviar por email (todos)
    ${TABLA}=    Leer Tabla Excel
    FOR    ${ALUMNO}    IN    @{TABLA}
        Procesar Alumno    ${ALUMNO}
    END


*** Keywords ***
Open Browser To Web
    RPA.FileSystem.Create Directory    ${OUTPUT_DIR}
    ${DOWNLOAD_DIR}=    Absolute Path    ${OUTPUT_DIR}
    ${OPTIONS}=    Build Chrome Download Options    ${DOWNLOAD_DIR}
    Open Browser    ${URL}    chrome    options=${OPTIONS}
    Maximize Browser Window


Leer Tabla Excel
    Open Workbook    ${EXCEL}
    ${TABLA}=    Read Worksheet As Table    header=True
    Close Workbook
    RETURN    ${TABLA}


Procesar Alumno
    [Arguments]    ${ALUMNO}

    Go To    ${URL}

    Preparar Descarga PDF    ${ALUMNO}

    Rellenar Formulario    ${ALUMNO}
    Enviar Formulario
    Esperar PDF Descargado
    Enviar Email Con PDF    ${ALUMNO}

    Log To Console    OK -> ${ALUMNO}[NIA] ${ALUMNO}[Nombre] ${ALUMNO}[Apellido]


Preparar Descarga PDF
    [Arguments]    ${ALUMNO}
    ${PDF_NAME}=    Catenate    SEPARATOR=    ${ALUMNO}[NIA]    .pdf
    ${PDF_REL}=     RPA.FileSystem.Join Path   ${OUTPUT_DIR}    ${PDF_NAME}
    ${PDF_PATH}=    Absolute Path    ${PDF_REL}
    Set Suite Variable    ${PDF_PATH}

    Run Keyword And Ignore Error    RPA.FileSystem.Remove File    ${PDF_PATH}
    Run Keyword And Ignore Error    RPA.FileSystem.Remove File    ${PDF_PATH}.crdownload


Rellenar Formulario
    [Arguments]    ${ALUMNO}
    Input Text    id:nombre      ${ALUMNO}[Nombre]
    Input Text    id:apellidos   ${ALUMNO}[Apellido]
    Input Text    id:direccion   ${ALUMNO}[Direccion]
    Input Text    id:nia         ${ALUMNO}[NIA]
    Input Text    id:correo      ${ALUMNO}[Correo]

    Select From List By Value    id:curso    ${ALUMNO}[Curso]

    Input Text    id:tel1        ${ALUMNO}[Telefono1]
    Input Text    id:tel2        ${ALUMNO}[Telefono2]

    Seleccionar Optativas    ${ALUMNO}

    ${IMG_NAME}=    Set Variable    ${ALUMNO}[Imagen]
    ${IMG_REL}=     RPA.FileSystem.Join Path       ${IMG_DIR}    ${IMG_NAME}
    ${IMG_ABS}=     Absolute Path   ${IMG_REL}
    Choose File     id:foto         ${IMG_ABS}


Seleccionar Optativas
    [Arguments]    ${ALUMNO}
    Click Element    xpath://input[@type="checkbox" and @value="${ALUMNO}[Optativa1]"]
    Click Element    xpath://input[@type="checkbox" and @value="${ALUMNO}[Optativa2]"]


Enviar Formulario
    Click Button    id:generarpdf


Esperar PDF Descargado
    Wait Until Keyword Succeeds    40s    1s    File Should Exist    ${PDF_PATH}

    ${CRDOWNLOAD}=    Catenate    SEPARATOR=    ${PDF_PATH}    .crdownload
    Wait Until Keyword Succeeds    40s    1s    File Should Not Exist    ${CRDOWNLOAD}

    Log To Console    PDF generado: ${PDF_PATH}


Enviar Email Con PDF
    [Arguments]    ${ALUMNO}

    ${FROM}=       Set Variable    ${ALUMNO}[Correo]

    ${SUBJECT}=    Catenate    SEPARATOR=    MATRÍCULA alumno    ${ALUMNO}[Nombre]    ${ALUMNO}[Apellido]
    ${BODY}=       Catenate    SEPARATOR=\n
    ...    Matrícula del alumno:
    ...    - Nombre: ${ALUMNO}[Nombre] ${ALUMNO}[Apellido]
    ...    - NIA: ${ALUMNO}[NIA]
    ...    - Curso: ${ALUMNO}[Curso]
    ...    Adjuntamos el PDF generado.

    Authorize SMTP    account=${FROM}    password=${PASSWORD}
    Send Message
    ...    sender=${FROM}
    ...    recipients=${TO}
    ...    subject=${SUBJECT}
    ...    body=${BODY}
    ...    attachments=${PDF_PATH}
    ...    html=False

    Log To Console    Email enviado a ${TO} desde ${FROM} con adjunto ${PDF_PATH}
