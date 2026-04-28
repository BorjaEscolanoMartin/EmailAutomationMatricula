*** Settings ***
Library    ./libraries/PdfProcessor.py
Library    OperatingSystem
*** Variables ***
${PDF_PATH}    ./test/1234A.pdf
${OUTPUT_DIR}  ./test/images

*** Tasks ***
Principal
    @{images}=    Extract Images From PDF    ${PDF_PATH}    ${OUTPUT_DIR}    
    Log To Console    Extracted images: @{images}
    FOR    ${image}    IN    @{images}
        Log To Console    Processing image: ${image}
        ${analisis}=    Read Qr From Image    ${image}
        #Log To Console    Analysis result: ${analisis}
        IF     ${analisis} == []
         Log To Console    No QR codes found in image: ${image}
            
        ELSE
           Log To Console    QR Codes in ${image}: ${analisis}
        END
        Remove File   ${image}
        #${qr_codes}=           ${image}
        #Log    QR Codes in ${image}: ${qr_codes}
    END