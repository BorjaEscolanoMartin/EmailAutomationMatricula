*** Settings ***
Library    OperatingSystem
Library    RPA.FileSystem
Library    Collections
Library    String
Library    Process
Library    ./qr/libraries/PdfProcessor.py

*** Variables ***
${PDF_DIR}          ./salida/pdf
${IMG_TMP_DIR}      ./salida/imagenes_tmp
${OUT_CSV}          ./salida/qr_resultados.csv
${OUT_JSON}         ./salida/qr_resultados.json

*** Tasks ***
4.2.2 - Leer QRs de todos los PDFs y generar CSV
    RPA.FileSystem.Create Directory    ${IMG_TMP_DIR}

    @{PDFS}=    OperatingSystem.List Files In Directory    ${PDF_DIR}    pattern=*.pdf    absolute=True
    ${N}=       Get Length    ${PDFS}
    Log To Console    PDFs detectados: ${N}

    ${ROWS}=    Create List

    FOR    ${PDF}    IN    @{PDFS}
        ${ROW}=    Procesar Un PDF    ${PDF}
        IF    $ROW is not None
            Append To List    ${ROWS}    ${ROW}
        ELSE
            Log To Console    [WARN] No se pudo leer QR en: ${PDF}
        END
    END

    Run Keyword And Ignore Error    RPA.FileSystem.Remove File    ${OUT_JSON}
    ${JSON}=    Evaluate    __import__("json").dumps($ROWS, ensure_ascii=False)    json
    RPA.FileSystem.Create File    ${OUT_JSON}    ${JSON}    encoding=UTF-8

    Run Process    python    ./qr/json_to_csv.py    ${OUT_JSON}    ${OUT_CSV}

    Log To Console    CSV generado (UTF-8): ${OUT_CSV}

*** Keywords ***
Procesar Un PDF
    [Arguments]    ${PDF}

    ${BASE}=    Get File Name    ${PDF}
    ${BASE}=    Replace String    ${BASE}    .pdf    ${EMPTY}
    ${TMP}=     RPA.FileSystem.Join Path    ${IMG_TMP_DIR}    ${BASE}
    RPA.FileSystem.Create Directory    ${TMP}

    Extract Images From Pdf    ${PDF}    ${TMP}

    @{IMGS}=    OperatingSystem.List Files In Directory    ${TMP}    pattern=*.png    absolute=True
    ${DATA}=    Set Variable    ${NONE}

    FOR    ${IMG}    IN    @{IMGS}
        ${TRY}=    Run Keyword And Ignore Error    Read Qr From Image    ${IMG}
        IF    $TRY[0] == 'PASS'
            ${DATA}=    Set Variable    ${TRY[1]}
            Exit For Loop
        END
    END

    RPA.FileSystem.Remove Directory    ${TMP}    recursive=True

    IF    $DATA is None
        RETURN    ${NONE}
    END

    Set To Dictionary    ${DATA}    pdf=${BASE}.pdf
    RETURN    ${DATA}
