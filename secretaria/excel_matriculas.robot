*** Settings ***
Library    RPA.Excel.Files
Library    RPA.FileSystem
Library    Collections
Library    OperatingSystem
Library    String

*** Variables ***
${OUT_JSON}     ./salida/qr_resultados.json
${XLSX_PATH}    ./salida/matriculas.xlsx
${SHEET}        matriculas

@{HEADERS}      nombre    apellidos    direccion    nia    curso    optativa1    optativa2    correo    tel1    tel2

*** Tasks ***
4.2.3 - Guardar datos de matrícula en Excel
    ${text}=    RPA.FileSystem.Read File    ${OUT_JSON}    encoding=UTF-8
    ${rows}=    Evaluate    __import__("json").loads($text)    json

    ${exists}=    Run Keyword And Return Status    OperatingSystem.File Should Exist    ${XLSX_PATH}
    IF    not $exists
        Create New Excel With Header
    END

    Open Workbook    ${XLSX_PATH}

    ${ok_sheet}=    Run Keyword And Return Status    Set Active Worksheet    ${SHEET}
    IF    not $ok_sheet
        Create Worksheet    ${SHEET}
        Set Active Worksheet    ${SHEET}
        Ensure Header Row
    END

    Ensure Header Row

    # Leer existentes
    ${existing}=         Read Worksheet As Table    header=True
    ${existing_nias}=    Create List

    FOR    ${r}    IN    @{existing}
        # Salta filas vacías
        ${is_empty}=    Row Is Empty    ${r}
        IF    $is_empty
            CONTINUE
        END

        ${nia_exist}=    Get Nia From Row    ${r}
        IF    $nia_exist
            Append To List    ${existing_nias}    ${nia_exist}
        END
    END

    # Añadir nuevos
    FOR    ${r}    IN    @{rows}
        ${nia}=    Get Nia From Row    ${r}
        IF    not $nia
            Log To Console    [WARN] Registro sin NIA, lo salto: ${r}
            CONTINUE
        END

        IF    $nia not in $existing_nias
            ${ordered}=    Create Dictionary
            FOR    ${h}    IN    @{HEADERS}
                ${val}=    Get Value Case Insensitive    ${r}    ${h}
                Set To Dictionary    ${ordered}    ${h}=${val}
            END
            ${rows_to_append}=    Create List    ${ordered}
            Append Rows To Worksheet    ${rows_to_append}    header=True
            Append To List    ${existing_nias}    ${nia}
        END
    END

    Save Workbook
    Close Workbook
    Log To Console    Excel actualizado: ${XLSX_PATH}

*** Keywords ***
Create New Excel With Header
    Create Workbook    ${XLSX_PATH}
    Create Worksheet    ${SHEET}
    Set Active Worksheet    ${SHEET}
    Ensure Header Row
    Save Workbook
    Close Workbook

Ensure Header Row
    ${table}=    Read Worksheet As Table
    ${n}=        Get Length    ${table}
    IF    $n == 0
        ${header_row}=    Create List    @{HEADERS}
        ${rows}=    Create List    ${header_row}
        Append Rows To Worksheet    ${rows}
    END

Row Is Empty
    [Arguments]    ${row}
    ${keys}=    Get Dictionary Keys    ${row}
    FOR    ${k}    IN    @{keys}
        ${v}=    Get From Dictionary    ${row}    ${k}
        IF    $v
            RETURN    ${False}
        END
    END
    RETURN    ${True}

Get Nia From Row
    [Arguments]    ${row}
    ${keys}=    Get Dictionary Keys    ${row}
    FOR    ${k}    IN    @{keys}
        ${k2}=    Convert To String    ${k}
        ${k2}=    Strip String    ${k2}
        ${k2}=    Convert To Lower Case    ${k2}
        IF    $k2 == 'nia'
            ${v}=    Get From Dictionary    ${row}    ${k}
            IF    $v
                RETURN    ${v}
            END
        END
    END
    RETURN    ${NONE}

Get Value Case Insensitive
    [Arguments]    ${row}    ${wanted}
    ${wanted2}=    Convert To Lower Case    ${wanted}
    ${keys}=    Get Dictionary Keys    ${row}
    FOR    ${k}    IN    @{keys}
        ${k2}=    Convert To String    ${k}
        ${k2}=    Strip String    ${k2}
        ${k2}=    Convert To Lower Case    ${k2}
        IF    $k2 == $wanted2
            ${v}=    Get From Dictionary    ${row}    ${k}
            RETURN    ${v}
        END
    END
    RETURN    ${EMPTY}
