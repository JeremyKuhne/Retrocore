; retrocore: style=strict

;; The tests of the keyboards: J and K in the menu.

;; Interrupt $8B: tests a keyboard by the Keyboard Adventure.
;; In: AH = 0 or 1 to show the picture, 'J' for the PCjr's keyboard, or 'K' for one with 83 keys
;; Out: DX = the error, two characters, and BX = its code, or DH = 0, carry = set, for a test
.proc TestByAdventure
    or ah, ah
    je ShowPicture
    cmp ah, 1
    je ShowPicture
    cmp ah, 'J'
    je Test
    cmp ah, 'K'
    je Test
    iret
    KeyboardTestTable:
    .word TestKeyboard62-ROM_BASE, TestKeyboard83-ROM_BASE
    ShowPicture:
    mov al, 12
    mov bp, KeyboardPicture-ROM_BASE
    int $81
    int $82
    iret
    Test:
    mov byte [KeyboardErrors], 0
    push ds
    cmp ah, 'K'
    je Keys83
    cs
    call word [KeyboardTestTable-ROM_BASE]
    jmps Done
    Keys83:
    cs
    call word [KeyboardTestTable+2-ROM_BASE]
    Done:
    pop ds
    mov dh, 0
    mov bl, dh
    cmp byte [KeyboardErrors], 0
    je Return
    mov bh, [KeyboardErrors]            ; the keyboard sent something wrong
    mov dx, $4220
    Return:
    stc
    retf 2
.endproc

;; A keyboard in the menu, for <ShowText>, with the tests' letters.
KeyboardPicture:
    .byte 7
    .byte 218, 196, 191, 192, 196, 217
    .byte 121, 122, 1, 10, 1, 253, 43, 109, 1, 10, 1, 250
    .byte 3
    .byte 179, 254
    .byte 253, 36, 109, 1, 10, 1, 0, 109, 1, 10, 1, 0, 109, 1, 10, 1
    .byte 0, 113, 121, 121, 250
    .byte 7
    .byte 135, 'J', 7, ',', 135, 'K'
    .byte 162, 162, 162, 253, 31, 128, 252
    .res $F5FFF-*

;; Makes the sum of these 8K 0.
TestsChecksum:
    .byte $7B
