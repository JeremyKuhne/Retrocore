;; MODEL 100 ROM: PLOT, UNPLOT, THE LCD'S DRIVERS, THE BUZZER AND THE ROUTINES FOR THE DEVICE ON PORTS $80-$83
;;
;; Runs at $744C-$770A. Model100.asm describes the ROM as a whole and how it is named.

;; Turns on the pixel at x, y on the LCD.
;;
;; Remarks: The LCD is ten HD44102 drivers, five across and two down, each 50 pixels wide and 32 high in four pages
;; of 8. The driver and its page come from x and y (PLTTOP or PLTBOT), and the pixel's byte is read, changed and
;; written back. The clock's interrupt is masked meanwhile.
;;
;; In:    D = x, 0 to 239, E = y, 0 to 63
;; Entry: UNPLOT = turns the pixel off
PLOT:
    .byte $F6                           ; ORI $AF: skips the next byte

UNPLOT:
    XRA A
    PUSH PSW
    CALL INTOFF                         ; mask the clock
    PUSH D
    MVI C,$FE
    MOV A,D

UNPLOT_1:
    INR C
    INR C
    MOV D,A
    SUI $32                             ; C = 2 per driver across, D = the column in it
    JNC UNPLOT_1
    MVI B,$00
    LXI H,PLTTOP
    MOV A,E
    RAL
    RAL
    RAL
    JNC UNPLOT_2
    LXI H,PLTBOT

UNPLOT_2:
    DAD B
    MOV B,A
    CALL LCDSEL                         ; select the driver
    MOV A,B
    ANI $C0
    ORA D
    MOV B,A
    MVI E,$01
    LXI H,CELBUF
    CALL LCDRD                          ; read the pixel's byte
    POP D
    MOV D,B
    MOV A,E
    ANI $07
    ADD A
    MOV C,A
    MVI B,$00
    LXI H,PLTTOP
    DAD B
    POP PSW
    MOV A,M
    LXI H,CELBUF
    JNZ UNPLOT_3
    CMA
    ANA M
    .byte $06                           ; MVI B,$B6: skips the next byte

UNPLOT_3:
    ORA M
    MOV M,A
    MOV B,D
    MVI E,$01
    CALL LCDWR
    JMP INTON

;; Writes or reads the 6 columns of the character cell at CELCOL, CELROW on the LCD.
;;
;; Remarks: CELTOP and CELBOT give the cell's driver and column; a cell that straddles two drivers, at columns 8, 16
;; and 33 from 0, is split between them, CELPTR keeping its place in the table.
;;
;; In:    D = 1 to write, 0 to read, HL = the 6 bytes
LCDCEL:
    PUSH H
    MVI E,$06
    LDA CELCOL
    CPI $08
    JZ LCDCEL_1                         ; column 8: 2 bytes in the first driver
    CPI $10
    JZ LCDCEL_2                         ; column 16: 4
    CPI $21
    JNZ LCDCEL_3                        ; column 33: 2; any other, all 6

LCDCEL_1:
    DCR E
    DCR E

LCDCEL_2:
    DCR E
    DCR E

LCDCEL_3:
    MOV C,A
    ADD C
    ADD C
    MOV C,A
    MVI B,$00
    LDA CELROW
    RAR
    RAR
    RAR
    LXI H,CELBOT
    JC LCDCEL_4
    LXI H,CELTOP

LCDCEL_4:
    DAD B
    MOV B,A
    CALL LCDSEL                         ; the cell's driver
    SHLD CELPTR
    MOV A,B
    ORA M
    MOV B,A
    POP H
    DCR D
    CALL LCDXFR
    INR D
    MVI A,$06
    SUB E
    RZ                                  ; all in one driver
    MOV E,A
    PUSH H
    LHLD CELPTR
    INX H
    CALL LCDSEL                         ; the next driver, from its column 0
    POP H
    MOV A,B
    ANI $C0
    MOV B,A
    DCR D
    .byte $DA                           ; JC $AFF6: skips the next two bytes, unless it jumps

;; Reads E bytes from the selected driver, from the page and column in B, into HL.
;;
;; In:    B = the page in bits 6 and 7 and the column, E = the bytes, HL = the buffer
;; Out:   HL = past the bytes
;; Entry: LCDWR = writes the E bytes at HL to it, LCDXFR = reads if zero is clear, writes if it is set
;; Keeps: BC, DE
LCDRD:
    .byte $F6                           ; ORI $AF: skips the next byte

LCDWR:
    XRA A

LCDXFR:
    PUSH D
    PUSH PSW
    MOV A,B
    CALL LCDWT
    OUT $FE                             ; the page and column
    JZ LCDXFR_1
    CALL LCDWT
    IN $FF                              ; a read starts with a dummy read

LCDXFR_1:
    POP PSW
    JNZ LCDXFR_3

LCDXFR_2:
    IN $FE
    RAL
    JC LCDXFR_2
    MOV A,M
    OUT $FF
    INX H
    DCR E
    JNZ LCDXFR_2
    POP D
    RET

LCDXFR_3:
    IN $FE
    RAL
    JC LCDXFR_3
    IN $FF
    MOV M,A
    INX H
    DCR E
    JNZ LCDXFR_3
    POP D
    RET

;; Sends command $3E, the display start page 0, to all the drivers.
LCDSTP:
    CALL LCDALL
    MVI A,$3E
    OUT $FE
    RET

;; Selects all the drivers, after a short wait.
;;
;; Out:   HL = DRVALL+2
LCDALL:
    MVI C,$03
    CALL DELAY
    LXI H,DRVALL

;; Selects the drivers whose bits are in the two bytes at HL: port $B9, and bits 0 and 1 of port $BA.
;;
;; Out:   HL = past them
LCDSEL:
    MOV A,M
    OUT $B9
    INX H
    IN $BA
    ANI $FC
    ORA M
    OUT $BA
    INX H
    RET

;; Waits while the LCD's drivers are busy, bit 7 of port $FE.
;;
;; Keeps: A, BC, DE, HL
LCDWT:
    PUSH PSW

LCDWT_1:
    IN $FE
    RAL
    JC LCDWT_1
    POP PSW
    RET

;; Three bytes for each of the 40 columns of the top four rows: the drivers' select bits, then the column in the
;; driver.
CELTOP:
    .byte $01, $00, $00, $01, $00, $06, $01, $00, $0C, $01, $00, $12, $01, $00, $18, $01
    .byte $00, $1E, $01, $00, $24, $01, $00, $2A, $01, $00, $30, $02, $00, $04, $02, $00
    .byte $0A, $02, $00, $10, $02, $00, $16, $02, $00, $1C, $02, $00, $22, $02, $00, $28
    .byte $02, $00, $2E, $04, $00, $02, $04, $00, $08, $04, $00, $0E, $04, $00, $14, $04
    .byte $00, $1A, $04, $00, $20, $04, $00, $26, $04, $00, $2C, $08, $00, $00, $08, $00
    .byte $06, $08, $00, $0C, $08, $00, $12, $08, $00, $18, $08, $00, $1E, $08, $00, $24
    .byte $08, $00, $2A, $08, $00, $30, $10, $00, $04, $10, $00, $0A, $10, $00, $10, $10
    .byte $00, $16, $10, $00, $1C, $10, $00, $22

;; The same for the bottom four rows.
CELBOT:
    .byte $20, $00, $00, $20, $00, $06, $20, $00, $0C, $20, $00, $12, $20, $00, $18, $20
    .byte $00, $1E, $20, $00, $24, $20, $00, $2A, $20, $00, $30, $40, $00, $04, $40, $00
    .byte $0A, $40, $00, $10, $40, $00, $16, $40, $00, $1C, $40, $00, $22, $40, $00, $28
    .byte $40, $00, $2E, $80, $00, $02, $80, $00, $08, $80, $00, $0E, $80, $00, $14, $80
    .byte $00, $1A, $80, $00, $20, $80, $00, $26, $80, $00, $2C, $00, $01, $00, $00, $01
    .byte $06, $00, $01, $0C, $00, $01, $12, $00, $01, $18, $00, $01, $1E, $00, $01, $24
    .byte $00, $01, $2A, $00, $01, $30, $00, $02, $04, $00, $02, $0A, $00, $02, $10, $00
    .byte $02, $16, $00, $02, $1C, $00, $02, $22

;; The select bits of all ten drivers.
DRVALL:
    .byte $FF, $03

;; The select bits of the five top drivers, two bytes each, for PLOT. Their first bytes, $01 to $10, and PLTBOT's,
;; $20 to $80, are also the masks of the 8 rows of a page, which PLOT takes at the row times 2.
PLTTOP:
    .byte $01, $00, $02, $00, $04, $00, $08, $00, $10, $00

;; The select bits of the five bottom drivers.
PLTBOT:
    .byte $20, $00, $40, $00, $80, $00, $00, $01, $00, $02

;; Waits C passes of a short loop.
;;
;; In:    C = the passes
;; Out:   C = 0
DELAY:
    DCR C
    JNZ DELAY
    RET

;; Masks the clock's interrupt, RST 7.5, and RST 5.5, and clears RST 7.5.
;;
;; Out:   A = $1D
INTOFF:
    DI
    MVI A,$1D
    SIM
    EI
    RET

;; Sounds the buzzer: 256 flips of port $BA's bit 5, the clock's interrupt masked meanwhile.
BELL:
    CALL INTOFF
    MVI B,$00

BELL_1:
    CALL BUZZ
    MVI C,$50
    CALL DELAY
    DCR B
    JNZ BELL_1
    JMP INTON

;; Flips the buzzer's bit, bit 5 of port $BA.
BUZZ:
    IN $BA
    XRI $20
    OUT $BA
    RET

;; Tells whether the optional I/O controller, on ports $80 to $83, is there (IOCFLG).
;;
;; Out:   zero = set if it is
IOCTST:
    LDA IOCFLG
    INR A
    RET

;; Looks for the optional I/O controller at start-up (IOINIT) and each half second (TICK): IOCFLG is $FF while port
;; $82's low three bits are zero, and the controller is reset when it first appears.
;;
;; Entry: IOCRST = resets the controller's ports
IOCPOL:
    LXI H,IOCFLG
    IN $82
    ANI $07
    JZ IOCPOL_1                         ; it answers
    MVI M,$00
    RET

IOCPOL_1:
    ORA M
    RNZ
    MVI M,$FF

IOCRST:
    MVI A,$C1
    OUT $83
    IN $80
    MVI A,$04
    OUT $81
    OUT $80
    RET

;; Asks the optional I/O controller for its status.
;;
;; Out:   A = the status, 0 to 3, carry = set if the controller is not there or SHIFT and BREAK stopped it
IOCSTA:
    CALL IOCTST
    STC
    RNZ
    MVI A,$03
    STA IOCCMD
    XRA A
    CALL IOCOUT
    CALL IOCIN
    RLC
    RLC
    ANI $03
    RET

;; Boots from the optional I/O controller: sends the command at IOCBTC, reads 256 bytes to $E000 (IOCBUF) and runs
;; them.
;;
;; Out:   carry = set if the controller refused or SHIFT and BREAK stopped it
IOCBOT:
    MVI A,$03
    STA IOCCMD
    LXI H,IOCBTC
    MVI B,$05

IOCBOT_1:
    MOV A,M
    CALL IOCOUT
    INX H
    DCR B
    JNZ IOCBOT_1
    CALL IOCIN
    ORA A
    STC
    RNZ
    LXI H,IOCBUF

IOCBOT_2:
    CALL IOCIN
    MOV M,A
    INX H
    DCR B
    JNZ IOCBOT_2
    JMP IOCBUF

;; Sends A to the optional I/O controller on port $80 when it is ready, with IOCCMD on port $81.
;;
;; Remarks: SHIFT and BREAK together stop the wait: the controller is reset and control goes back to the caller's
;; caller, as if the caller had returned with carry set.
;;
;; In:    A = the byte
IOCOUT:
    PUSH PSW

IOCOUT_1:
    CALL SHFBRK                         ; SHIFT and BREAK stop it
    JC IOCOUT_2
    IN $82
    RLC
    JNC IOCOUT_1
    LDA IOCCMD
    OUT $81
    POP PSW
    OUT $80
    RET

IOCOUT_2:
    POP PSW

IOCOUT_3:
    POP PSW                             ; the caller's return: its caller returns
    CALL IOCRST
    STC
    RET

;; Reads a byte from the optional I/O controller when it has one ready, stopping as IOCOUT does.
;;
;; Out:   A = the byte
IOCIN:
    CALL SHFBRK
    JC IOCOUT_3
    IN $82
    ANI $20
    JZ IOCIN
    IN $80
    RET
