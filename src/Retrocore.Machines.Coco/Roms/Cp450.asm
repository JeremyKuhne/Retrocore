;; PROLOGICA CP 450 DISK BASIC: THE CODE PROLOGICA ADDED TO DISK EXTENDED COLOR BASIC 1.1 ($D8D0-$DEFF)
;;
;; The CP 450 is the disk drive and controller Prológica made for its CP 400. Its controller's ROM is Disk Extended
;; Color BASIC 1.1 with other messages and one more command, SO08, where SO is sistema operacional, operating system.
;; <SO08> puts <Z80BOOT> in RAM from address 0 and gives the machine to a Z80, which reads a system disk's first
;; sector and runs it. The ROM's start also sets up a chip at <VIDEO80>. No document found describes either board, so what this file says of them comes from this code.
;;
;; DiskBasic.asm includes this file, where Tandy's ROM is unused, when CLONE is <CLONE_CP400>.
;;
;; Maintained by hand. CocoRomSourceTests check that the ROM assembles byte-identically.

;; A chip of eight registers, which <INIT80> sets up.
;;
;; Two zeros to the second register and then a table of eleven bytes to the first are how a Signetics 2672 video
;; timing controller is reset and set up, which would make this a terminal's text screen for the Z80.
VIDEO80 = $FF60

;; A write here, whatever the value, gives the machine to the Z80.
Z80GO = $FF78

;; Where the Z80 loads the system disk's first sector, and runs it.
Z80LOAD = $C780

;; Where the Z80 moves <Z80LOADER>, clear of the memory it starts in.
Z80RUN = $2000

;; The Z80's text screen, which <Z80BOOT> points the SAM's display at.
Z80SCREEN = $FC00

; Unused. These are the bytes the ROM holds: a piece of a CP/M debugger, in 8080 code.
    .byte $19, $D1, $C1, $78, $FE, $05, $D2, $02, $18, $7C, $B7, $C2, $5D, $18, $7D, $FE
    .byte $02, $D2, $5D, $18, $E3, $CD, $23, $1B, $E1, $67, $41, $3E, $FE, $CD, $FC, $17
    .byte $A4, $41, $67, $7D, $CD, $FC, $17, $B4, $12, $C3, $16, $0F, $05, $C8, $07, $C3
    .byte $FC, $17, $C2, $1B, $18, $7C, $B7, $C2, $5D, $18, $45, $E1, $7E, $B7, $21, $C1
    .byte $21, $FA, $17, $18, $21, $F1, $21, $70, $C3, $16, $0F, $E5, $CD, $4C, $1B, $D1
    .byte $73, $23, $72, $C3, $16, $0F, $E5, $D5, $C5, $3A, $5B, $00, $E6, $7F, $CA, $46
    .byte $18, $16, $00, $5F, $21, $80, $00, $19, $7E, $FE, $1A, $CA, $58, $18, $21, $5B
    .byte $00, $34, $B7, $C3, $59, $18, $0E, $14, $11, $5C, $00, $CD, $AF, $0E, $B7, $C2
    .byte $58, $18, $32, $5B, $00, $C3, $31, $18, $37, $C1, $D1, $E1, $C9, $CD, $D1, $18
    .byte $3E, $3F, $CD, $79, $18, $C3, $16, $0F, $0E, $0A, $11, $6C, $21, $CD, $AF, $0E
    .byte $21, $6E, $21, $22, $6A, $21, $C9, $3E, $20, $E5, $D5, $C5, $5F, $0E, $02, $CD
    .byte $AF, $0E, $C1, $D1, $E1, $C9, $7E, $B7, $C8, $CD, $79, $18, $23, $C3, $86, $18
    .byte $CD, $9C, $18, $FE, $7F, $C8, $FE, $61, $D8, $E6, $5F, $C9, $E5, $21, $6D, $21
    .byte $7E, $B7, $3E, $0D, $CA, $B0, $18, $35, $2A, $6A, $21, $7E, $23, $22, $6A, $21
    .byte $E1, $C9, $FE, $0A, $D2, $BC, $18, $C6, $30, $C3, $79, $18, $C6, $37, $C3, $79
    .byte $18, $F5, $1F, $1F, $1F, $1F, $E6, $0F, $CD, $B2, $18, $F1, $E6, $0F, $C3, $B2
    .byte $18, $3E, $0D, $CD, $79, $18, $3E, $0A, $C3, $79, $18, $C5, $D5, $E5, $0E, $0B
    .byte $CD, $AF, $0E, $E6, $01, $E1, $D1, $C1, $C9, $EB, $D5, $EB, $CD, $23, $19, $D1
    .byte $3A, $4A, $21, $B7, $C0, $CD, $F3, $20, $C8, $CD, $77, $18, $3E, $2E, $CD, $79
    .byte $18, $5E, $2B, $7E, $CD, $79, $18, $1D, $C2, $02, $19, $C9, $E5, $3A, $4A, $21
    .byte $B7, $D1, $C0, $CD, $F3, $20, $C8, $CD, $D1, $18, $CD, $01, $19, $3E, $3A, $CD
    .byte $79, $18, $C9, $7C, $CD, $C1, $18, $7D, $C3, $C1, $18, $FE, $7E, $D2, $35, $19
    .byte $FE, $20, $D2, $79, $18, $3E, $2E, $C3, $79, $18, $EB, $2A, $66, $21, $7D, $93
    .byte $6F, $7C, $9A, $EB, $C9, $FE, $2F, $C8, $FE, $2B, $C8, $FE, $2D, $C8, $FE, $0D
    .byte $C8, $FE, $2C, $C8, $FE, $29, $C8, $FE, $20, $C9, $D6, $30, $FE, $0A, $D8, $C6
    .byte $F9, $FE, $10, $D8, $C3, $5D, $18, $EB, $5E, $23, $56, $23, $EB, $C9, $D5, $CD
    .byte $90, $18, $2A, $B2, $21, $F5, $4E, $79, $FE, $10, $D2, $5D, $18, $F1, $EB, $D5
    .byte $F5, $2A, $6A, $21, $E5, $2A, $6C, $21, $E5, $EB, $0C, $CD, $45, $19, $CA, $A0
    .byte $19, $0D, $CA, $BA, $19, $2B, $BE, $C2, $BA, $19, $CD, $90, $18, $C3, $8B, $19
    .byte $0D, $C2, $BA, $19, $E1, $E1, $E1, $CD, $48, $19, $CA, $B3, $19, $CD, $90, $18
    .byte $C3, $C3, $19, $E1, $23, $5E, $23, $56, $E1, $C9, $E1, $22, $6C, $21, $E1, $22
    .byte $6A, $21, $F1, $E1, $F5, $7E, $2F, $85, $6F, $3E, $FF, $8C, $67, $2B, $2B, $F1
    .byte $C3, $75, $19, $EB, $21, $00, $00, $FE, $2E, $CA, $6E, $19, $FE, $40, $C2, $EB
    .byte $19, $CD, $6E, $19, $E5, $EB, $5E, $23, $56, $E1, $C9, $FE, $3D, $C2, $FA, $19
    .byte $CD, $6E, $19, $E5, $EB, $5E, $16, $00, $E1, $C9, $FE, $27, $C2, $1E, $1A, $EB
    .byte $CD, $9C, $18, $FE, $20, $DA, $5D, $18, $FE, $27, $C2, $19, $1A, $CD, $9C, $18
    .byte $CD, $48, $19, $C8, $FE, $27, $C2, $5D, $18, $53, $5F, $C3, $00, $1A, $FE, $23
    .byte $C2, $42, $1A, $CD, $90, $18, $CD, $48, $19, $CA, $40, $1A, $D6, $30, $FE, $0A
    .byte $D2, $5D, $18, $29, $44, $4D, $29, $29, $09, $4F, $06, $00, $09, $C3, $23, $1A
    .byte $EB, $C9, $FE, $5E, $C2, $59, $1A, $D5, $2A, $F2, $21, $5E, $23, $56, $23, $CD
    .byte $90, $18, $FE, $5E, $CA, $4B, $1A, $E1, $C9, $CD, $5A, $19, $29, $29, $29, $29
    .byte $B5, $6F, $CD, $90, $18, $CD, $48, $19, $C2, $42, $1A, $EB, $C9, $EB, $22, $1E
    .byte $21, $EB, $73, $23, $72, $23, $E5, $21, $5D, $21, $34, $E1, $C9, $FE, $2D, $C2
    .byte $88, $1A, $11, $00, $00, $C3, $AE, $1A, $FE, $2B, $C2, $95, $1A, $EB, $2A, $1E
    .byte $21, $EB, $C3, $9D, $1A, $CD, $D3, $19, $FE, $2B, $C2, $AB, $1A, $D5, $CD, $90
    .byte $18, $CD, $D3, $19, $C1, $EB, $09, $EB, $C3, $98, $1A, $FE, $2D, $C0, $CD, $90
    .byte $18, $D5, $CD, $D3, $19, $C1, $F5, $79, $93, $5F, $78, $9A, $57, $F1, $C3, $98
    .byte $1A, $CD, $90, $18, $21, $4B, $21, $36, $00, $FE, $57, $C2, $D3, $1A, $36, $FF
    .byte $CD, $90, $18, $21, $5D, $21, $36, $00, $23, $FE, $0D, $CA, $15, $1B, $FE, $2C
    .byte $C2, $EE, $1A, $3E, $80, $32, $5D, $21, $11, $00, $00, $C3, $F1, $1A, $CD, $7D
    .byte $1A, $CD, $6D, $1A, $FE, $0D, $CA, $15, $1B, $CD, $90, $18, $CD, $7D, $1A, $CD
    .byte $6D, $1A, $FE, $0D, $CA, $15, $1B, $CD, $90, $18, $CD, $7D, $1A, $CD, $6D, $1A
    .byte $FE, $0D, $C2, $5D, $18, $11, $5D, $21, $1A, $FE, $81, $CA, $5D, $18, $13, $B7
    .byte $07, $0F, $C9, $E5, $D5, $21, $4A, $1D, $58, $16, $00, $19, $4E, $D1, $E1, $7E
    .byte $11, $C0, $21, $B7, $FA, $3A, $1B, $11, $F0, $21, $EB, $7E, $EB, $C9, $CD, $23
    .byte $1B, $0D, $CA, $49, $1B, $1F, $C3, $41, $1B, $E6, $01, $C9, $D6, $06, $EB, $5F
    .byte $16, $00, $19, $5E, $16, $FF, $21, $F8, $21, $19, $C9, $CD, $4C, $1B, $5E, $23
    .byte $56, $EB, $C9, $78, $FE, $05, $D2, $7D, $1B, $D5, $CD, $3E, $1B, $D1, $B7, $3E
    .byte $2D, $CA, $79, $18, $7E, $B7, $F2, $79, $18, $2F, $C3, $79, $18, $F5, $7E, $B7
    .byte $FA, $8B, $1B, $CD, $79, $18, $3E, $3D, $C3, $91, $1B, $2F, $CD, $79, $18, $3E
    .byte $27, $CD, $79, $18, $F1, $C2, $A8, $1B, $7E, $B7, $21, $C1, $21, $FA, $A3, $1B
    .byte $21, $F1, $21, $7E, $CD, $C1, $18, $C9, $D5, $CD, $5B, $1B, $CD, $23, $19, $D1
    .byte $C9, $CD, $D1, $18, $CD, $77, $18, $06, $00, $C5, $E5, $CD, $63, $1B, $E1, $C1
    .byte $04, $23, $78, $FE, $0B, $D0, $FE, $05, $DA, $B9, $1B, $CD, $77, $18, $C3, $B9
    .byte $1B, $11, $35, $1D, $21, $2A, $1D, $CD, $B1, $1B, $11, $45, $1D, $21, $3A, $1D
    .byte $21, $3A, $1D, $CD, $77, $18, $CD, $20, $1F, $F5, $D5, $C5, $2A, $F6, $21, $2A
    .byte $F6, $21, $2A, $F6, $21, $22, $0C, $00, $21, $10, $00, $36, $FF, $CD, $06, $00
    .byte $C3, $63, $1C, $0E, $00, $FE, $CB, $CA, $12, $1C, $FE, $DD, $D8, $E6, $CF, $FE
    .byte $CD, $C0, $23, $7E, $4F, $CD, $C1, $18, $C9, $2B, $22, $66, $21, $2A, $F6, $21
    .byte $7E, $CD, $C1, $18, $7E, $CD, $03, $1C, $23, $CD, $3A, $19, $DA, $63, $1C, $F5
    .byte $CD, $77, $18, $F1, $B3, $CA, $4A, $1C, $5E, $23, $56, $79, $FE, $36, $C2, $44
    .byte $1C, $7A, $53, $5F, $CD, $EA, $18, $C3, $63, $1C, $7E, $CD, $C1, $18, $2A, $F6
    .byte $21, $7E, $E6, $C7, $FE, $00, $C2, $63, $1C, $23, $5E, $16, $00, $2B, $19, $EB
    .byte $CD, $EA, $18, $2A, $F6, $21, $7E

;; Sets up the chip at <VIDEO80>, then starts BASIC. <DKINIT> ends by jumping here.
INIT80:
    PSHS A,B,X,Y
    LDX #INIT80_TABLE
    LDB #INIT80_END-INIT80_TABLE
    CLR VIDEO80+1                   ; reset
    CLR VIDEO80+1
    LDY #VIDEO80
INIT80_BYTE:
    LDA ,X+
    STA ,Y
    DECB
    BNE INIT80_BYTE
    LDY #VIDEO80+2
    LDA #$30
    STA ,Y+
    CLR ,Y+
    STA ,Y+
    CLR ,Y
    LDA #$30                        ; the same values again
    STA VIDEO80+4
    CLR VIDEO80+5
    LDA #$3B
    STA VIDEO80+1
    LDA #$80
    STA VIDEO80+6
    CLR VIDEO80+7
    PULS A,B,X,Y
    JMP COLDST_RSTFLG
INIT80_TABLE:
    .byte $58, $22, $1B, $44, $18, $4F, $AA, $2B, $30, $10, $80
INIT80_END:

;; The Z80's program, which <SO08> copies to address 0, where a Z80 starts. It sets the SAM for 64K of RAM and a
;; text screen at <Z80SCREEN>, sets up the PIAs, clears the screen, moves <Z80LOADER> to <Z80RUN> and runs it.
Z80BOOT:
.cpu Z80
    .logicalorg 0
    LD [SAMREG+$1F],A               ; map type: all RAM
    LD [SAMREG+$1D],A               ; 64K chips
    LD [SAMREG+$13],A               ; the display at $FC00: offset bits 1 to 6
    LD [SAMREG+$11],A
    LD [SAMREG+$0F],A
    LD [SAMREG+$0D],A
    LD [SAMREG+$0B],A
    LD [SAMREG+$09],A
    LD A,$30                        ; the PIAs' data directions
    LD [PIA0+1],A
    LD [PIA0+3],A
    LD [PIA1+1],A
    LD [PIA1+3],A
    XOR A
    LD [PIA0],A                     ; the keyboard's rows in
    CPL
    LD [PIA0+2],A                   ; its columns out
    LD A,$FE
    LD [PIA1],A
    LD A,$FA
    JP Z80BOOT_PIAS

; At $0038, where a Z80 goes on an interrupt in mode 1: it drops the interrupted address and returns to the caller's.
    POP IY
    RETI

Z80BOOT_PIAS:
    LD [PIA1+2],A
    LD A,$34                        ; and their data registers again
    LD [PIA0+1],A
    LD [PIA0+3],A
    LD [PIA1+1],A
    LD [PIA1+3],A
    LD BC,0                         ; a wait, which ends on its first pass: $FFFF has equal bytes
Z80BOOT_WAIT:
    DEC BC
    LD A,C
    CP B
    JR NZ,Z80BOOT_WAIT
    LD SP,$1000
    JP Z80BOOT_MOVE

; The same for a nonmaskable interrupt, but a Z80 goes to $0066 for one, so nothing gets here.
    POP IY
    RETN

Z80BOOT_MOVE:
    EXX
    CALL Z80CLEAR
    LD HL,Z80LOADER_COPY
    LD DE,Z80RUN
    LD BC,Z80LOADER_END-Z80LOADER
    LDIR
    JP Z80RUN
Z80LOADER_COPY:

    .logicalorg Z80RUN
;; Reads track 0's sector 1 of drive 0, 512 bytes, to <Z80LOAD>, complements it and runs it. It tries three times,
;; and then shows <Z80FAIL> and stays there; it does so too when the complemented sector starts with $E5, the byte
;; CP/M fills a new disk with.
Z80LOADER:
    LD A,3
    LD [Z80TRIES],A
    LD A,1
    OUT [0],A
Z80LOADER_TRY:
    LD A,$09                        ; motor on, drive 0
    LD [DSKREG],A
    LD A,$03                        ; restore: to track 0
    LD [FDCREG],A
    LD B,16
Z80LOADER_DELAY:
    DJNZ Z80LOADER_DELAY
Z80LOADER_SEEK:
    LD A,[FDCREG]
    RRA
    JR C,Z80LOADER_SEEK             ; busy
    DI
    LD HL,Z80LOAD
    LD BC,FDCREG
    LD DE,FDCREG+3
    LD IX,Z80LOADER_BYTE
    LD A,1
    LD [FDCREG+2],A                 ; sector 1
    LD A,$80                        ; read a sector
    LD [FDCREG],A
    LD A,$A9                        ; double density, and the CPU halted until each byte is ready
    PUSH BC
    LD B,5
Z80LOADER_DELAY2:
    DJNZ Z80LOADER_DELAY2
    POP BC
    LD [DSKREG],A
Z80LOADER_BYTE:
    LD A,[BC]
    RRA
    JR NC,Z80LOADER_READ            ; no longer busy
    LD A,[DE]
    LD [HL],A
    INC HL
    JP [IX]
Z80LOADER_READ:
    LD A,[FDCREG]
    AND $9C                         ; not ready, not found, CRC error or lost data
    JR Z,Z80LOADER_OK
    LD A,[Z80TRIES]
    DEC A
    LD [Z80TRIES],A
    JP NZ,Z80LOADER_TRY
Z80LOADER_FAIL:
    LD HL,Z80FAIL
    LD DE,Z80SCREEN
Z80LOADER_SHOW:
    LD A,[HL]
    CP 0
    JR Z,Z80LOADER_FAIL
    LD [DE],A
    INC HL
    INC DE
    JR Z80LOADER_SHOW
Z80LOADER_OK:
    LD HL,Z80LOAD
    LD DE,0                         ; E = the pages done
Z80LOADER_PAGE:
    LD B,0
Z80LOADER_CPL:
    LD A,[HL]
    CPL
    LD [HL],A
    INC HL
    DJNZ Z80LOADER_CPL
    INC E
    LD A,E
    CP 2
    JR Z,Z80LOADER_RUN
    JR Z80LOADER_PAGE
Z80LOADER_RUN:
    LD A,[Z80LOAD]
    CP $E5
    JP Z,Z80LOADER_FAIL
    EI
    JP Z80LOAD

;; "FALHA DE SISTEMA !!! (TECLE <RESET> )", system failure, press RESET, in the VDG's codes, ended by a zero.
Z80FAIL:
    .byte $46, $41, $4C, $48, $41, $60, $44, $45, $60, $53, $49, $53, $54, $45, $4D, $41
    .byte $60, $61, $61, $61, $60, $68, $54, $45, $43, $4C, $45, $60, $7C, $52, $45, $53
    .byte $45, $54, $7E, $60, $69, $00

;; The tries <Z80LOADER> has left.
Z80TRIES:
    .byte 0
Z80LOADER_END:

    .logicalorg Z80LOADER_COPY+Z80LOADER_END-Z80LOADER
;; Clears the Z80's text screen.
Z80CLEAR:
    LD DE,Z80SCREEN
    LD BC,512
Z80CLEAR_BYTE:
    LD A,$60                        ; a space
    LD [DE],A
    INC DE
    DEC BC
    LD A,B
    OR C
    JR NZ,Z80CLEAR_BYTE
    RET
    .byte $25, $39                  ; unused
    .logicalorg
.cpu M6809

;; Runs SO08: copies <Z80BOOT> to RAM at address 0, over BASIC's own variables, and gives the machine to the Z80. If
;; the 6809 gets it back, BASIC resets.
SO08:
    ORCC #$50                       ; no interrupts
    LDX #Z80BOOT
    LDU #0
SO08_BYTE:
    LDB ,X+
    STB ,U+
    CMPX #SO08
    BNE SO08_BYTE
    STB Z80GO
    NOP
    JMP RESVEC
