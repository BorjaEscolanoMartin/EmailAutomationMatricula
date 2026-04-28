*** Settings ***
Library           Process
Library           OperatingSystem

*** Tasks ***
Pipeline
    Run Step    matricula1.robot
    Run Step    qr_batch.robot
    Run Step    excel_matriculas.robot
    Run Step    enviar_correos.robot
    Log To Console    \n✅ Pipeline terminado (4/4). Revisa log/report de cada paso o el output general.\n

*** Keywords ***
Run Step
    [Arguments]    ${robot_file}
    File Should Exist    ${robot_file}
    Log To Console    \n=== Ejecutando: ${robot_file} ===
    ${python}=    Evaluate    __import__('sys').executable    sys
    ${result}=    Run Process    ${python}    -m    robot    ${robot_file}
    Log    ${result.stdout}    console=True
    Log    ${result.stderr}    console=True
    Should Be Equal As Integers    ${result.rc}    0    msg=El paso '${robot_file}' ha fallado (rc=${result.rc}). Revisa output.xml/log.html/report.html de ese robot.
