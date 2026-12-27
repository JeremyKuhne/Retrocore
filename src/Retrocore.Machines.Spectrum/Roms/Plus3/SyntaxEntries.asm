; retrocore: style=strict

;; The entries of the +2A's and +3's ROM 1 for the printer's channel in ROM 3, and the bytes to the calls of other ROMs.

    .res $3D00 - *                      ; not used
    JP CallSerialRoutine                ; <SyntaxRomEntry>
    JP ReadSerial                       ; <SyntaxRomInput>
    JP PrintSerial                      ; <SyntaxRomOutput>
    .res $3E80 - *                      ; not used
