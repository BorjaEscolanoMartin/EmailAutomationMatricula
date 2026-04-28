*** Settings ***
Library    RPA.FileSystem
Library    Collections
Library    ./qr/libraries/SmtpSender.py

*** Variables ***
${OUT_JSON}     ./salida/qr_resultados.json

${SMTP_HOST}    localhost
${SMTP_PORT}    2587
${SMTP_USER}    secretaria@iessequeros.com
${SMTP_PASS}    secretaria123
${SENDER}       secretaria@iessequeros.com

*** Tasks ***
4.2.4 - Enviar correos de respuesta de matrícula
    ${text}=    RPA.FileSystem.Read File    ${OUT_JSON}    encoding=UTF-8
    ${rows}=    Evaluate    __import__("json").loads($text)    json

    FOR    ${r}    IN    @{rows}
        ${to}=       Get From Dictionary    ${r}    correo
        ${nia}=      Get From Dictionary    ${r}    nia
        ${subject}=  Set Variable    Respuesta a MATRÍCULA ${nia} del IES SEQUEROS
        ${body}=     Build Body    ${r}

        Send Auth Email
        ...    ${SMTP_HOST}
        ...    ${SMTP_PORT}
        ...    ${SMTP_USER}
        ...    ${SMTP_PASS}
        ...    ${SENDER}
        ...    ${to}
        ...    ${subject}
        ...    ${body}

        Log To Console    OK enviado a ${to} (NIA ${nia})
    END

*** Keywords ***
Build Body
    [Arguments]    ${r}
    ${body}=    Catenate    SEPARATOR=\n
    ...    Hola,
    ...
    ...    Hemos recibido correctamente la matrícula. Datos:
    ...    - Nombre: ${r['nombre']} ${r['apellidos']}
    ...    - Dirección: ${r['direccion']}
    ...    - NIA: ${r['nia']}
    ...    - Curso: ${r['curso']}
    ...    - Optativa 1: ${r['optativa1']}
    ...    - Optativa 2: ${r['optativa2']}
    ...    - Tel1: ${r['tel1']}
    ...    - Tel2: ${r['tel2']}
    ...
    ...    Un saludo,
    ...    Secretaría IES Sequeros
    RETURN    ${body}
