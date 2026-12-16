; The disk controller's program, from its first table to its vectors. Most labels are still the addresses the
; disassembler gave them; the commands are named after the Lisa Hardware Reference Manual (LHRM83), section 6.3.2
; and figures 6-6a to 6-6r.

; Variables in the 6504's page zero and the shared RAM that are not named yet.

D_0009 = $0009
D_000A = $000A
D_000B = $000B
D_000C = $000C
D_000D = $000D
D_0010 = $0010
D_0015 = $0015
D_0016 = $0016
D_0017 = $0017
D_0019 = $0019
D_001A = $001A
D_001B = $001B
D_001C = $001C
D_0020 = $0020
D_0021 = $0021
D_0022 = $0022
D_0023 = $0023
D_0024 = $0024
D_0025 = $0025
D_0026 = $0026
D_0027 = $0027
D_0028 = $0028
D_0029 = $0029
D_002A = $002A
D_002B = $002B
D_002C = $002C
D_002E = $002E
D_002F = $002F
D_0030 = $0030
D_0031 = $0031
D_0032 = $0032
D_0033 = $0033
D_0034 = $0034
D_0035 = $0035
D_0038 = $0038
D_0039 = $0039
D_003A = $003A
D_003B = $003B
D_003C = $003C
D_003D = $003D
D_003E = $003E
D_0040 = $0040
D_0041 = $0041
D_0042 = $0042
D_0043 = $0043
D_0044 = $0044
D_0045 = $0045
D_0046 = $0046
D_0047 = $0047
D_0048 = $0048
D_0049 = $0049
D_004A = $004A
D_004B = $004B
D_004C = $004C
D_004D = $004D
D_004E = $004E
D_004F = $004F
D_0050 = $0050
D_0051 = $0051
D_0052 = $0052
D_0053 = $0053
D_0054 = $0054
D_0055 = $0055
D_0056 = $0056
D_0057 = $0057
D_0058 = $0058
D_0059 = $0059
D_005C = $005C
D_005D = $005D
D_005E = $005E
D_005F = $005F
D_0060 = $0060
D_0061 = $0061
D_0062 = $0062
D_0063 = $0063
D_0064 = $0064
D_0065 = $0065
D_0066 = $0066
D_0067 = $0067
D_0068 = $0068
D_0069 = $0069
D_006E = $006E
D_006F = $006F
D_0070 = $0070
D_0071 = $0071
D_0072 = $0072
D_0073 = $0073
D_0074 = $0074
D_0075 = $0075
D_0076 = $0076
D_0077 = $0077
D_0078 = $0078
D_0079 = $0079
D_007B = $007B
D_007D = $007D
D_007E = $007E
D_01D0 = $01D0
D_01D1 = $01D1
D_01D2 = $01D2
D_01D3 = $01D3
D_01F5 = $01F5
D_01F6 = $01F6
D_01F7 = $01F7
D_01F8 = $01F8
D_01F9 = $01F9
D_0200 = $0200
D_0201 = $0201
D_0202 = $0202
D_0203 = $0203
D_0204 = $0204
D_0205 = $0205
D_02FF = $02FF
D_0300 = $0300
D_0301 = $0301
D_0302 = $0302
D_0303 = $0303
D_0304 = $0304
D_0305 = $0305
D_03FE = $03FE
D_03FF = $03FF

.org $1000
WriteTranslate:
    .byte $96, $97, $9A, $9B, $9D, $9E, $9F, $A6, $A7, $AB, $AC, $AD, $AE, $AF, $B2, $B3
    .byte $B4, $B5, $B6, $B7, $B9, $BA, $BB, $BC, $BD, $BE, $BF, $CB, $CD, $CE, $CF, $D3
    .byte $D6, $D7, $D9, $DA, $DB, $DC, $DD, $DE, $DF, $E5, $E6, $E7, $E9, $EA, $EB, $EC
    .byte $ED, $EE, $EF, $F2, $F3, $F4, $F5, $F6, $F7, $F9, $FA, $FB, $FC, $FD, $FE, $FF
    .byte $96, $97, $9A, $9B, $9D, $9E, $9F, $A6, $A7, $AB, $AC, $AD, $AE, $AF, $B2, $B3
    .byte $B4, $B5, $B6, $B7, $B9, $BA, $BB, $BC, $BD, $BE, $BF, $CB, $CD, $CE, $CF, $D3
    .byte $D6, $D7, $D9, $DA, $DB, $DC, $DD, $DE, $DF, $E5, $E6, $E7, $E9, $EA, $EB, $EC
    .byte $ED, $EE, $EF, $F2, $F3, $F4, $F5, $F6, $F7, $F9, $FA, $FB, $FC, $FD, $FE, $FF
    .byte $96, $97, $9A, $9B, $9D, $9E, $9F, $A6, $A7, $AB, $AC, $AD, $AE, $AF, $B2, $B3
    .byte $B4, $B5, $B6, $B7, $B9, $BA, $BB, $BC, $BD, $BE, $BF, $CB, $CD, $CE, $CF, $D3
    .byte $D6, $D7, $D9, $DA, $DB, $DC, $DD, $DE, $DF, $E5, $E6, $E7, $E9, $EA, $EB, $EC
    .byte $ED, $EE, $EF, $F2, $F3, $F4, $F5, $F6, $F7, $F9, $FA, $FB, $FC, $FD, $FE, $FF
    .byte $96, $97, $9A, $9B, $9D, $9E, $9F, $A6, $A7, $AB, $AC, $AD, $AE, $AF, $B2, $B3
    .byte $B4, $B5, $B6, $B7, $B9, $BA, $BB, $BC, $BD, $BE, $BF, $CB, $CD, $CE, $CF, $D3
    .byte $D6, $D7, $D9, $DA, $DB, $DC, $DD, $DE, $DF, $E5, $E6, $E7, $E9, $EA, $EB, $EC
    .byte $ED, $EE, $EF, $F2, $F3, $F4, $F5, $F6, $F7, $F9, $FA, $FB, $FC, $FD, $FE, $FF
SpeedWindows:
    .byte $03, $23, $02, $E2, $02, $9C, $02, $57, $02, $15, $03, $43, $02, $FE, $02, $B7
    .byte $02, $70, $02, $2B, $03, $30, $02, $ED, $02, $A7, $02, $62, $02, $1E, $03, $36
    .byte $02, $F3, $02, $AD, $02, $66, $02, $22
FunctionChecks:
    .byte $0F, $4F, $01, $EB, $8B, $6B, $0B, $0F, $4F, $00
CommandChecks:
    .byte $0B, $00, $00, $10, $10, $00, $00
D_1139:
    .byte $D5, $C0, $A7, $89, $64, $1E, $04, $09, $A8, $64, $02, $82, $4F
SectorsPerZone:
    .byte $0C, $0B, $0A, $09, $08
AddressMark:
    .byte $D5, $AA, $96, $DE, $AA
DataMark:
    .byte $D5, $AA, $AD, $DE, $AA
L_1155:
    lda D_0035
    ldy #$04
L_1159:
    cmp ZoneStarts,y
    bcs L_1161
    dey
    bne L_1159
L_1161:
    rts
ZoneStarts:
    .byte $00, $10, $20, $30, $40
L_1167:
    lsr a
    lsr a
    sta D_006E
    txa
    and #$C0
    ora D_006E
    lsr a
    lsr a
    sta D_006E
    tya
    and #$C0
    ora D_006E
    lsr a
    lsr a
    tax
    lda WriteTranslate,x
    rts
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00
ReadTranslate:
    .byte $00, $01, $98, $99, $02, $03, $9C, $04, $05, $06, $A0, $A1, $A2, $A3, $A4, $A5
    .byte $07, $08, $A8, $A9, $AA, $09, $0A, $0B, $0C, $0D, $B0, $B1, $0E, $0F, $10, $11
    .byte $12, $13, $B8, $14, $15, $16, $17, $18, $19, $1A, $C0, $C1, $C2, $C3, $C4, $C5
    .byte $C6, $C7, $C8, $C9, $CA, $1B, $CC, $1C, $1D, $1E, $D0, $D1, $D2, $1F, $D4, $D5
    .byte $20, $21, $D8, $22, $23, $24, $25, $26, $27, $28, $E0, $E1, $E2, $E3, $E4, $29
    .byte $2A, $2B, $E8, $2C, $2D, $2E, $2F, $30, $31, $32, $F0, $F1, $33, $34, $35, $36
    .byte $37, $38, $F8, $39, $3A, $3B, $3C, $3D, $3E, $3F
L_1200:
    ldy #$00
    beq L_1206
L_1204:
    ldy D_002B
L_1206:
    bit D_0035
    bvc L_1210
    lda #$01
    ora D_0033
    sta D_0033
L_1210:
    jsr L_1536
    lda D_0038
    jsr L_126C
    lda D_0039
    jsr L_126C
    lda D_003A
    jsr L_126C
    ldx D_0035
    jsr L_1260
    ldx D_0034
    jsr L_1260
    ldx D_0033
    jsr L_1260
    ldx D_0025
    jsr L_1260
    lda D_0035
    eor D_0034
    eor D_0033
    eor D_0025
    tax
    lda WriteTranslate,x
    sta SenseModeOn
    sta SenseModeOff
    nop
    nop
    nop
    lda D_003B
    jsr L_126C
    lda D_003C
    jsr L_126C
    lda D_0046
    jsr L_126C
    jsr L_1BD3
    jmp L_1A00
L_1260:
    lsr D_006E
    lda WriteTranslate,x
L_1265:
    sta SenseModeOn
    sta SenseModeOff
L_126B:
    rts
L_126C:
    nop
    nop
    clc
    bcc L_1265
L_1271:
    jsr L_13CD
    ldy #$00
    ldx #$08
    lda SenseModeOff
L_127B:
    iny
    bne L_1281
    dex
    beq L_12EC
L_1281:
    lda WriteModeOff
    bpl L_1281
L_1286:
    cmp D_0038
    bne L_127B
    stx D_005D
L_128C:
    lda WriteModeOff
    bpl L_128C
    cmp D_0039
    bne L_1286
    sty D_005C
L_1297:
    lda WriteModeOff
    bpl L_1297
    cmp D_003A
    bne L_1286
    ldx #$04
    lda #$00
L_12A4:
    sta D_0055
L_12A6:
    ldy WriteModeOff
    bpl L_12A6
    lda ReadTranslate - $96,y
    sta D_0050,x
    eor D_0055
    dex
    bpl L_12A4
    tax
    bne L_12FB
L_12B8:
    lda WriteModeOff
    bpl L_12B8
    cmp D_003B
    bne L_12F1
    lda #$01
    bit D_0052
    beq L_12CD
    lda #$40
    ora D_0054
    sta D_0054
L_12CD:
    lda WriteModeOff
    bpl L_12CD
    cmp D_003C
    ; Sun Remarketing's ROM leaves out this check of the address field's second closing byte.
.if SUN_800K
    nop
    nop
.else
    bne L_12F1
.endif
    lda D_0035
    cmp D_0054
    bne L_1300
    lda D_0034
    cmp D_0053
    bne L_12F6
    clc
    lda D_0051
    sta D_0009
L_12E7:
    clv
    lda SenseModeOn
    rts
L_12EC:
    inc D_004B
    sec
    bcs L_12E7
L_12F1:
    inc D_004C
    sec
    bcs L_12E7
L_12F6:
    inc D_004D
    sec
    bcs L_12E7
L_12FB:
    inc D_004F
    sec
    bcs L_12E7
L_1300:
    inc D_004E
    sec
    bcs L_12E7
L_1305:
    ldx #$00
    lda #$20
    bit D_0033
    bne L_130E
    inx
L_130E:
    lda Phase0On
    lda Phase1On
    lda HeadSelectOff,x
    rts
L_1318:
    ldx #$01
    bne L_130E
L_131C:
    ldx #$00
    beq L_130E
L_1320:
    jsr L_131C
L_1323:
    lda Phase1Off
L_1326:
    lda Phase2Off
L_1329:
    lda SenseModeOn
    lda WriteModeOff
    asl a
    rts
L_1331:
    clc
L_1332:
    jsr L_131C
    lda Phase0Off
    bcc L_1326
    bcs L_1323
L_133C:
    sec
    bcs L_1332
L_133F:
    sta Phase3On
    nop
    nop
    sta Phase3Off
    rts
L_1348:
    sta Phase2On
    lda #$00
    beq L_1354
L_134F:
    sta Phase2Off
    lda #$FF
L_1354:
    sta D_0021
    jsr L_1318
    sta Phase0Off
    jmp L_133F
L_135F:
    jsr L_134F
    lda #$50
    jsr L_1DD0
L_1367:
    jsr L_131C
    lda Phase2Off
    rts
L_136E:
    stx D_0059
L_1370:
    jsr L_1318
    sta Phase0Off
    sta Phase1Off
    ldx D_0059
    sta Phase2Off,x
    jmp L_133F
L_1381:
    lda #$01
    sta D_006E
    jsr L_1318
    sta Phase1Off
    sta Phase2Off
    jsr L_133F
L_1391:
    jsr L_1DBF
    jsr L_1329
    bcs L_13A1
    lda #$0F
    sta D_000D
    dec D_006E
    bpl L_1391
L_13A1:
    rts
L_13A2:
    jsr L_1370
L_13A5:
    jsr L_1381
    dec D_0058
    bne L_13A5
    rts
L_13AD:
    jsr L_1155
L_13B0:
    sty D_0023
    lda D_0010,y
    ldy #$07
L_13B7:
    sta Phase0Off
    asl a
    bcc L_13C0
    sta Phase0On
L_13C0:
    sta SpeedClockOn
    sta SpeedClockOff
    dey
    bpl L_13B7
    sta Phase0On
    rts
L_13CD:
    jsr L_1305
    sta Phase0Off
    sta Phase1Off
    sta Phase2On
    rts
Unclamp:
    jsr L_1318
    sta Phase2On
    lda Phase3On
    lda #$96
    jsr L_1DD0
    lda Phase3Off
    lda #$00
    sta D_0020
    clc
    rts
L_13F1:
    ldx #$1E
L_13F3:
    sta Phase0Off,x
    dex
    dex
    bpl L_13F3
    lda SenseModeOn
    sta DriveEnableOn
    ldy #$00
    jmp L_13B0
L_1405:
    lda #$01
    sta D_000A
    jsr L_1318
    sta Phase2On
    sec
    lda WriteModeOff
    bmi L_1428
    dec D_0024
    clc
    sta Phase0Off
    lda #$02
    ldx WriteModeOff
    bpl L_1426
    inc D_000A
    ora #$20
L_1426:
    sta D_0025
L_1428:
    rts
Reset:
    cld
    sei
L_142B:
    sta DiagnosticOff
    sta InterruptOff
    sta DisableOff
    ldx #$CF
    txs
    jsr L_13F1
    nop
    nop
    nop
    ; Apple's ROM calls an RTS here, the end of a checksum routine nothing calls; Sun Remarketing's leaves the call out.
.if SUN_800K
    nop
    nop
    nop
.else
    jsr L_14E4
.endif
    lda #$00
    jsr L_1DD0
    lda #$00
    jsr L_1DD0
    ldx #$BF
    lda #$00
L_144E:
    sta GoByte,x
    dex
    bne L_144E
    sta GoByte
    ldx #$0D
L_1457:
    lda D_1139,x
    sta D_0010,x
    dex
    bpl L_1457
    ldx #$04
L_1461:
    lda AddressMark,x
    sta D_0038,x
    lda DataMark,x
    sta D_0070,x
    dex
    bpl L_1461
    dec D_0046
    ldx #$3F
    stx D_007D
    ldx #$80
    stx D_007E
    lda D_0017
    sta D_0042
    bne L_1488
L_147E:
    inc D_0028
    dec D_0040
    bne L_1496
    dec D_0041
    bne L_1496
L_1488:
    jsr L_14E5
    dec D_0042
    bne L_1496
    jsr L_1348
    lda D_0017
    sta D_0042
L_1496:
    lda GoByte
    bpl L_147E
    jsr TakeCommand
    jmp L_147E
    .byte $60
    lda #$00
    tay
    sta D_005C
    sta D_005D
    sta D_0043
    lda #$10
    sta D_0044
    tax
L_14AF:
    clc
    iny
    lda D_005C
    adc (D_0043),y
    sta D_005C
    dey
    lda D_005D
    adc (D_0043),y
    sta D_005D
    clc
    bpl L_14C2
    sec
L_14C2:
    rol D_005C
    rol D_005D
    iny
    iny
    bne L_14AF
    inc D_0044
    dex
    bne L_14AF
    lda D_005C
    bne L_14D7
    lda D_005D
    beq L_14E4
L_14D7:
    lda #$0B
    sta D_000B
    sta DisableOff
    sta DiagnosticOn
    jmp L_17DE
L_14E4:
    rts
L_14E5:
    lda D_0024
    bne L_14EE
    jsr L_1405
    bcs L_1515
L_14EE:
    sta DiagnosticOff
    jsr L_133C
    bcs L_1511
    lda D_0020
    bne L_1515
    lda #$C8
    jsr L_1DD0
    jsr L_1D54
    dec D_0020
    jsr L_1722
    bcc L_1515
    lda #$10
    ora D_002F
    sta D_002F
    bne L_1515
L_1511:
    lda #$00
    sta D_0020
L_1515:
    sta DiagnosticOn
L_1518:
    lda D_002F
    and #$70
    beq L_1522
    ora #$80
    sta D_002F
L_1522:
    and D_002C
    sta D_002E
    beq L_152C
    sta InterruptOn
    rts
L_152C:
    sta InterruptOff
    rts
D_1530:
    .byte $FF, $FC, $F3, $CF, $3F, $FF
L_1536:
    lda #$FF
    sta WriteRequestOn
    sta WriteModeOn
    lda SenseModeOff
    ldx #$05
    stx D_006E
L_1545:
    nop
    nop
    nop
L_1548:
    pha
    pla
    nop
    lda D_1530,x
    sta SenseModeOn
    lda SenseModeOff
    dex
    bpl L_1545
    ldx #$05
    dey
    bne L_1548
    lda #$FF
    jmp L_126C
L_1561:
    ldy Buffer
    ldx D_01F5
    lda D_01F6
    jsr L_1167
    sta D_005E
    ldy D_0200
    ldx D_0201
    lda D_0202
    jsr L_1167
    sta D_005F
    ldy D_02FF
    ldx D_0300
    lda D_0301
    jsr L_1167
    sta D_0047
    ldy D_0302
    ldx D_0303
    lda D_0304
    jsr L_1167
    sta D_003D
    ldy D_03FE
    ldx D_03FF
    lda #$00
    jsr L_1167
    sta D_003E
    ldy D_0061
    ldx D_0062
    lda D_0063
    jsr L_1167
    sta D_0060
    rts
TakeCommand:
    ldy D_007D
    ldx #$07
L_15B6:
    lda GoByte,x
    sta D_0030,x
    sta (D_007E),y
    dey
    dex
    bpl L_15B6
    sty D_007D
    iny
    bne L_15C9
    ldy #$3F
    sty D_007D
L_15C9:
    cmp #$81
    beq RunFunction
    cmp #$80
    beq L_15F8
    sec
    sbc #$83
    bcc L_15DA
    cmp #$08
    bcc L_15DE
L_15DA:
    lda #$01
    bne L_15FA
L_15DE:
    tax
    sta D_002A
    lda CommandChecks,x
    jsr CheckParameters
    bcs L_15FA
    lda D_002A
    asl a
    tax
    jsr RunCommand
    lda D_002A
    beq L_1600
    cmp #$01
    beq L_1600
L_15F8:
    lda #$00
L_15FA:
    sta Status
    lda #$00
    sta GoByte
L_1600:
    rts
RunCommand:
    lda D_160B,x
    pha
    lda Commands,x
    pha
    rts
Commands:
    .byte $71
D_160B:
    .byte $17, $4C, $17, $52, $17, $5D, $17, $66, $17, $E8, $17, $DA, $17
RunFunction:
    lda D_002E
    beq L_1623
    lda #$09
L_161E:
    jsr L_15FA
    beq L_164C
L_1623:
    ldx D_0031
    cpx #$0A
    bcc L_162D
    lda #$01
    bne L_161E
L_162D:
    lda FunctionChecks,x
    jsr CheckParameters
    jsr L_15FA
    bcs L_164C
    jsr L_1729
    lda D_0031
    asl a
    tax
    jsr CallFunction
    sta DisableOff
    sta DiagnosticOn
    bcc L_165F
    sta Status
L_164C:
    ldy D_007D
    cpy #$3F
    bne L_1656
    ldy #$06
    bne L_165B
L_1656:
    tya
    clc
    adc #$07
    tay
L_165B:
    lda Status
    sta (D_007E),y
L_165F:
    lda #$40
    ora D_002F
    sta D_002F
    jmp L_1518
CallFunction:
    lda D_1678,x
    pha
    lda Functions,x
    pha
    sta DiagnosticOff
    sta DisableOn
    rts
Functions:
    .byte $E1
D_1678:
    .byte $18, $C7, $19, $D9, $13, $DC, $1B, $18, $1C, $DC, $1B, $1C, $1C, $DD, $18, $CA
    .byte $19, $BD, $1D
CheckParameters:
    sta D_006E
    beq L_16A6
    ldx #$0E
L_1691:
    lsr D_006E
    bcc L_16A2
    stx D_006F
    lda D_1713,x
    pha
    lda ParameterChecks,x
    pha
    rts
L_16A0:
    ldx D_006F
L_16A2:
    dex
    dex
    bpl L_1691
L_16A6:
    lda #$00
    clc
    rts
L_16AA:
    sec
    rts
    lda D_0032
    cmp #$80
    bne L_16B6
    lda D_0020
    bne L_16BA
L_16B6:
    lda #$07
    bne L_16AA
L_16BA:
    jsr L_1722
    bcs L_16A0
    lda #$08
    bne L_16AA
    lda #$03
    ldy D_0033
    beq L_16A0
    cpy #$01
    bne L_16AA
    ldy #$02
    cpy D_000A
    bne L_16AA
    beq L_16A0
    jsr L_1155
    lda D_0034
    cmp SectorsPerZone,y
    bcc L_16A0
    lda #$04
    bne L_16AA
    lda D_0035
    cmp #$50
    bcc L_16A0
    lda #$05
    bne L_16AA
    lda D_0031
    and #$77
    beq L_16A0
    lda #$06
    bne L_16AA
    inc Confirm
    beq L_16A0
    lda #$0A
    bne L_16AA
    jsr L_1320
    bcs L_16A0
    lda #$14
    bne L_16AA
    lda D_0035
    ora D_0033
    beq L_16A0
    lda #$0A
    bne L_16AA
ParameterChecks:
    .byte $07
D_1713:
    .byte $17, $FE, $16, $F6, $16, $EC, $16, $E2, $16, $D4, $16, $C2, $16, $AB, $16
L_1722:
    lda #$80
    and D_002C
    adc #$F8
    rts
L_1729:
    lda D_0019
    sta D_0026
    lda D_001A
    sta D_0027
    lda D_0017
    sta D_0042
    lda D_0033
    beq L_173D
    lda #$20
    sta D_0033
L_173D:
    lda #$00
    sta D_0040
    sta D_0041
    sta D_007B
    ldx #$07
L_1747:
    sta D_0048,x
    dex
    bpl L_1747
    rts
CallUserProgram:
    jsr L_17E4
    jmp (D_0031)
ClearInterruptStatus:
    lda D_0031
    eor #$FF
    and D_002F
    sta D_002F
    jmp L_1518
DriveEnable:
    lda D_0031
    ora D_002C
    sta D_002C
    jmp L_1518
DriveDisable:
    lda D_0031
    eor #$FF
    and D_002C
    sta D_002C
    jmp L_1518
Seek:
    jsr L_1729
    jsr L_15FA
L_1778:
    ldx #$00
    stx D_0056
    stx D_0057
    stx D_0059
    dex
    stx D_000C
    lda D_0021
    bne L_178C
    dec D_0057
    jsr L_134F
L_178C:
    lda D_0035
    cmp D_0022
    bne L_1798
    lda D_0057
    beq L_17D1
    bne L_17BF
L_1798:
    dec D_0056
    sec
    sbc D_0022
    bcs L_17A5
    eor #$FF
    adc #$01
    inc D_0059
L_17A5:
    sta D_0058
    lda D_0016
    sta D_0069
    jsr L_1155
    cpy D_0023
    beq L_17BC
    jsr L_13B0
    lda D_0058
    jsr L_1D37
    sta D_0069
L_17BC:
    jsr L_13A2
L_17BF:
    lda D_001C
    ldx D_0057
    bne L_17C7
    lda D_0069
L_17C7:
    jsr L_1DD0
    lda D_0035
    sta D_0022
    jsr CalibrateSpeed
L_17D1:
    jsr L_134F
    ldx #$00
    stx D_000C
    jmp L_1305
GoAway:
    jsr L_17E1
L_17DE:
    jmp L_17DE
L_17E1:
    jsr L_1348
L_17E4:
    lda #$00
    jmp L_15FA
RomWait:
    jsr L_17E1
L_17EC:
    lda GoByte
    cmp #$69
    bne L_17EC
L_17F2:
    cmp GoByte
    beq L_17F2
    sec
    adc GoByte
    bne L_17EC
    jmp L_142B
    .byte $00, $00
L_1800:
    jsr L_13CD
    jsr L_18AE
    bcc L_1809
    rts
L_1809:
    ldy #$F4
L_180B:
    inc D_0044
L_180D:
    ldx WriteModeOff
    bpl L_180D
    lda ReadTranslate - $96,x
    asl a
    asl a
    tax
    asl a
    asl a
    sta D_006E
    txa
    and #$C0
L_181F:
    ldx WriteModeOff
    bpl L_181F
    ora ReadTranslate - $96,x
    sta (D_0043),y
    lda D_006E
    iny
    bne L_1830
    inc D_0044
L_1830:
    ldx WriteModeOff
    bpl L_1830
    and #$C0
    ora ReadTranslate - $96,x
    sta (D_0043),y
    iny
    beq L_1854
    lda D_006E
    asl a
    asl a
L_1843:
    ldx WriteModeOff
    bpl L_1843
    and #$C0
    ora ReadTranslate - $96,x
    sta (D_0043),y
    iny
    beq L_180B
    bne L_180D
L_1854:
    ldx WriteModeOff
    bpl L_1854
    lda ReadTranslate - $96,x
    asl a
    asl a
    tay
    and #$C0
L_1861:
    ldx WriteModeOff
    bpl L_1861
    ora ReadTranslate - $96,x
    sta D_0061
    tya
    asl a
    asl a
    tay
    and #$C0
L_1871:
    ldx WriteModeOff
    bpl L_1871
    ora ReadTranslate - $96,x
    sta D_0062
    tya
    asl a
    asl a
L_187E:
    ldx WriteModeOff
    bpl L_187E
    ora ReadTranslate - $96,x
    sta D_0063
L_1888:
    lda WriteModeOff
    bpl L_1888
    cmp D_0073
    bne L_189F
L_1891:
    lda WriteModeOff
    bpl L_1891
    cmp D_0074
    bne L_189F
    clc
L_189B:
    lda SenseModeOn
    rts
L_189F:
    inc D_0049
    sec
    bcs L_189B
    inc D_004A
    sec
    bcs L_189B
L_18A9:
    inc D_0048
    sec
    bcs L_189B
L_18AE:
    lda SenseModeOff
    ldx #$00
    ldy #$20
L_18B5:
    dey
    beq L_18A9
L_18B8:
    lda WriteModeOff
    bpl L_18B8
L_18BD:
    cmp D_0070
    bne L_18B5
    stx D_0043
L_18C3:
    lda WriteModeOff
    bpl L_18C3
    cmp D_0071
    bne L_18BD
    stx D_0044
L_18CE:
    lda WriteModeOff
    bpl L_18CE
    cmp D_0072
    bne L_18BD
    clc
L_18D8:
    lda WriteModeOff
    bpl L_18D8
    rts
ReadBruteForce:
    lda #$FF
    bne L_18E4
Read:
    lda #$00
L_18E4:
    sta D_0068
    jsr Seek
L_18E9:
    jsr L_1271
    bcs L_18FE
    jsr L_1800
    bcs L_18FE
    ldx D_0068
    bne L_1905
    jsr L_1974
    bcc L_1905
    inc D_004A
L_18FE:
    jsr L_1906
    bcc L_18E9
    lda #$17
L_1905:
    rts
L_1906:
    dec D_0026
    beq L_191D
    clc
    lda D_004B
    adc D_004E
    beq L_192B
    cmp D_0027
    beq L_192C
    cmp D_007B
    beq L_192B
    sta D_007B
    bne L_1921
L_191D:
    dec D_0027
    beq L_192C
L_1921:
    jsr L_1D5B
    jsr L_1778
    lda D_0019
    sta D_0026
L_192B:
    clc
L_192C:
    rts
L_192D:
    lda #$00
    sta D_0061
    sta D_0062
    sta D_0043
    sta D_0044
    inc D_0044
    ldy #$F4
L_193B:
    asl a
    php
    adc #$00
    sta D_0063
    plp
    lda (D_0043),y
    tax
    eor D_0063
    sta (D_0043),y
    txa
    adc D_0061
    sta D_0061
    iny
    bne L_1953
    inc D_0044
L_1953:
    lda (D_0043),y
    tax
    adc D_0062
    sta D_0062
    txa
    eor D_0061
    sta (D_0043),y
    iny
    beq L_1973
    lda (D_0043),y
    tax
    eor D_0062
    sta (D_0043),y
    txa
    adc D_0063
    iny
    bne L_193B
    inc D_0044
    bne L_193B
L_1973:
    rts
L_1974:
    lda #$00
    sta D_0064
    sta D_0065
    sta D_0043
    sta D_0044
    inc D_0044
    ldy #$F4
L_1982:
    asl a
    php
    adc #$00
    sta D_0066
    plp
    lda (D_0043),y
    eor D_0066
    sta (D_0043),y
    adc D_0064
    sta D_0064
    iny
    bne L_1998
    inc D_0044
L_1998:
    lda (D_0043),y
    eor D_0064
    sta (D_0043),y
    adc D_0065
    sta D_0065
    iny
    beq L_19B4
    lda (D_0043),y
    eor D_0065
    sta (D_0043),y
    adc D_0066
    iny
    bne L_1982
    inc D_0044
    bne L_1982
L_19B4:
    cmp D_0062
    bne L_19C6
    lda D_0066
    cmp D_0063
    bne L_19C6
    lda D_0064
    cmp D_0061
    bne L_19C6
    clc
    rts
L_19C6:
    sec
    rts
Write:
    jsr L_192D
WriteBruteForce:
    jsr L_1561
    jsr Seek
L_19D1:
    jsr L_1271
    bcc L_1A00
    jsr L_1906
    bcc L_19D1
    lda #$18
    rts
L_19DE:
    jsr L_126B
    jsr L_1AF7
    ldx D_0300
    lda WriteTranslate,x
    nop
    nop
    jsr L_1AF7
    ldx D_0301
    lda WriteTranslate,x
    pha
    pla
    jmp L_1AF7
    .byte $00, $00, $00, $00, $00, $00
L_1A00:
    jsr L_1BB8
    lda D_005E
    ldy #$00
    sty D_0044
    nop
    nop
L_1A0B:
    nop
    nop
    nop
    sta SenseModeOn
    lda SenseModeOff
    lda D_01F9,y
    inc D_006E
    lsr a
    lsr a
    sta D_006E
    ldx Buffer,y
    lda WriteTranslate,x
    sta SenseModeOn
    lda SenseModeOff
    lda D_01F8,y
    and #$C0
    ora D_006E
    lsr a
    lsr a
    sta D_006E
    ldx D_01F5,y
    lda WriteTranslate,x
    sta SenseModeOn
    lda SenseModeOff
    lda D_01F7,y
    and #$C0
    ora D_006E
    lsr a
    lsr a
    sta D_006E
    ldx D_01F6,y
    lda WriteTranslate,x
    sta SenseModeOn
    lda SenseModeOff
    ldx D_006E
    lda WriteTranslate,x
    iny
    iny
    iny
    cpy #$09
    bne L_1A0B
    ldx #$FD
    inc D_0044
    sta SenseModeOn
    lda SenseModeOff
    jsr L_1B9E
    lda D_005F
    ldy #$00
L_1A74:
    nop
    nop
    nop
    sta SenseModeOn
    lda SenseModeOff
    lda D_0205,y
    inc D_006E
    lsr a
    lsr a
    sta D_006E
    ldx D_0200,y
    lda WriteTranslate,x
    sta SenseModeOn
    lda SenseModeOff
    lda D_0204,y
    and #$C0
    ora D_006E
    lsr a
    lsr a
    sta D_006E
    ldx D_0201,y
    lda WriteTranslate,x
    sta SenseModeOn
    lda SenseModeOff
    lda D_0203,y
    and #$C0
    ora D_006E
    lsr a
    lsr a
    sta D_006E
    ldx D_0202,y
    lda WriteTranslate,x
    sta SenseModeOn
    lda SenseModeOff
    ldx D_006E
    lda WriteTranslate,x
    iny
    iny
    iny
    cpy #$FC
    bne L_1A74
    inc D_0044
    ldx #$FC
    sta SenseModeOn
    lda SenseModeOff
    jsr L_1B9E
    ldy D_0047
    ldx D_02FF
    lda WriteTranslate,x
    sty SenseModeOn
    ldy SenseModeOff
    jsr L_19DE
    pha
    pla
    lda D_003D
    ldy #$02
    bne L_1B02
    nop
    inc D_006E
    ldx D_006E
L_1AF7:
    sta SenseModeOn
    lda SenseModeOff
    rts
    .byte $00, $00
L_1B00:
    nop
    nop
L_1B02:
    nop
    sta SenseModeOn
    lda SenseModeOff
    lda D_0305,y
    inc D_006E
    lsr a
    lsr a
    sta D_006E
    ldx D_0300,y
    lda WriteTranslate,x
    sta SenseModeOn
    lda SenseModeOff
    lda D_0304,y
    and #$C0
    ora D_006E
    lsr a
    lsr a
    sta D_006E
    ldx D_0301,y
    lda WriteTranslate,x
    sta SenseModeOn
    lda SenseModeOff
    lda D_0303,y
    and #$C0
    ora D_006E
    lsr a
    lsr a
    sta D_006E
    ldx D_0302,y
    lda WriteTranslate,x
    sta SenseModeOn
    lda SenseModeOff
    ldx D_006E
    lda WriteTranslate,x
    iny
    iny
    iny
    cpy #$FB
    bne L_1B00
    ldx #$FB
    inc D_0044
    sta SenseModeOn
    lda SenseModeOff
    jsr L_1B9E
    lda D_003E
    ldx #$FD
    stx D_0043
    cmp D_006F
    sta SenseModeOn
    lda SenseModeOff
    jsr L_1B9A
    lda D_0060
    ldx #$61
    ldy D_0045
    sty D_0044
    sta SenseModeOn
    lda SenseModeOff
    jsr L_1B9E
    nop
    lda D_0073
    jsr L_1265
    lda D_0074
    jsr L_126C
    lda D_0046
    jsr L_126C
    jmp L_1BD3
L_1B9A:
    ldy #$01
    bne L_1BA2
L_1B9E:
    stx D_0043
    ldy #$00
L_1BA2:
    lda (D_0043),y
    nop
    tax
    lda WriteTranslate,x
    sta SenseModeOn
    lda SenseModeOff
    iny
    cpy #$03
    beq L_1BB7
    nop
    bne L_1BA2
L_1BB7:
    rts
L_1BB8:
    ldy #$01
    jsr L_1536
    lda D_0070
    jsr L_126C
    lda D_0071
    jsr L_126C
    lda D_0072
    jsr L_126C
    ldx D_0034
    stx D_006E
    jmp L_1260
L_1BD3:
    lda WriteModeOff
    lda SenseModeOn
    lda WriteRequestOff
    rts
Format:
    jsr L_1D1A
    lda #$07
    sta D_002B
    jsr L_1D54
    bcs L_1C62
L_1BE9:
    jsr L_1778
    ldy D_0023
    lda SectorsPerZone,y
    sta D_0067
    jsr L_1C78
    lda D_0031
    cmp #$05
    beq L_1C22
    lda D_000A
    cmp #$02
    bne L_1C0D
    lda #$20
    sta D_0033
    jsr L_1C78
    lda #$00
    sta D_0033
L_1C0D:
    inc D_0035
    lda D_0035
    cmp #$50
    bcc L_1BE9
    dec D_0035
    bne L_1C22
Verify:
    lda #$4F
    sta D_0035
VerifyTrack:
    jsr L_1D54
    bcs L_1C62
L_1C22:
    jsr L_1778
    ldy D_0023
    lda SectorsPerZone,y
    sta D_0067
    jsr L_1CDD
    bcs L_1C50
    lda D_0031
    cmp #$05
    bcs L_1C4E
    lda D_000A
    cmp #$02
    bne L_1C4A
    lda #$20
    sta D_0033
    jsr L_1CDD
    bcs L_1C50
    lda #$00
    sta D_0033
L_1C4A:
    dec D_0035
    bpl L_1C22
L_1C4E:
    clc
    rts
L_1C50:
    lda D_0035
    sta D_01D1
    lda D_0033
    and #$20
    beq L_1C5D
    lda #$01
L_1C5D:
    sta D_01D2
    lda #$15
L_1C62:
    rts
D_1C63:
    .byte $00, $05, $0A, $0F, $14, $19, $1E, $23, $28, $2D, $32, $37, $3C, $41, $46, $4B
D_1C73:
    .byte $6C, $63, $5A, $51, $48
L_1C78:
    jsr L_1305
    lda D_0067
    sta D_0078
    lsr a
    adc #$00
    sta D_0076
    lda #$00
    sta D_0077
    sta D_0075
    sta D_0034
    jsr L_1200
    dec D_0078
    inc D_0075
L_1C93:
    ldx D_0077
    beq L_1C99
    ldx #$FF
L_1C99:
    inx
    stx D_0077
    lda D_0075,x
    sta D_0034
    inc D_0075,x
    jsr L_1204
    dec D_0078
    bne L_1C93
    lda #$00
    sta D_0034
    jsr L_1271
    bcs L_1CD3
    lda D_005D
    cmp #$08
    bne L_1CCA
    ldy D_002B
    lda D_1C63,y
    cmp D_005C
    bcs L_1CD3
    ldy D_0023
    adc D_1C73,y
    cmp D_005C
    bcs L_1CD2
L_1CCA:
    lda #$0E
    cmp D_002B
    beq L_1CD2
    inc D_002B
L_1CD2:
    rts
L_1CD3:
    lda #$04
    cmp D_002B
    beq L_1CD2
    dec D_002B
    bne L_1C78
L_1CDD:
    jsr L_1305
    lda #$00
    sta D_0034
    sta D_01D0
L_1CE7:
    lda D_0019
    sta D_0026
L_1CEB:
    jsr L_1271
    bcs L_1D09
    jsr L_1800
    bcs L_1D09
    jsr L_1974
    bcs L_1D09
L_1CFA:
    inc D_0034
    lda D_0034
    cmp D_0067
    bne L_1CE7
    lda D_01D0
    bne L_1D08
    clc
L_1D08:
    rts
L_1D09:
    dec D_0026
    bne L_1CEB
    ldy D_01D0
    lda D_0034
    sta D_01D3,y
    inc D_01D0
    bne L_1CFA
L_1D1A:
    lda #$00
    tay
L_1D1D:
    sta D_0200,y
    sta D_0300,y
    iny
    bne L_1D1D
    ldy #$0B
L_1D28:
    sta Buffer,y
    dey
    bpl L_1D28
    sta D_0061
    sta D_0062
    sta D_0063
    jmp L_1561
L_1D37:
    cmp #$0D
    bcs L_1D4C
    tay
    lda #$00
L_1D3E:
    adc #$02
    dey
    bne L_1D3E
    sta D_006E
    lda D_0015
    sec
    sbc D_006E
    bcs L_1D4F
L_1D4C:
    lda D_0016
    rts
L_1D4F:
    cmp D_0016
    bcc L_1D4C
    rts
L_1D54:
    lda D_0021
    bne L_1D5B
    jsr L_135F
L_1D5B:
    ldy #$00
    sty D_0022
    jsr L_13B0
    dey
    sty D_000C
    ldx #$00
    jsr L_136E
    ldx #$04
    stx D_0079
L_1D6E:
    jsr L_1381
    dec D_0079
    bne L_1D6E
    lda #$08
    jsr L_1DD0
    ldx #$64
    stx D_0079
L_1D7E:
    jsr L_1331
    bcs L_1D8C
    jsr L_1381
    dec D_0079
    bne L_1D7E
    beq L_1DB3
L_1D8C:
    ldx #$01
    jsr L_136E
    ldx #$64
    stx D_006F
L_1D95:
    dec D_006F
    beq L_1DB7
    jsr L_1381
    jsr L_1331
    bcs L_1D95
    lda #$64
    sbc D_006F
    jsr L_1D37
    jsr L_1DD0
    jsr CalibrateSpeed
L_1DAE:
    ldx #$00
    stx D_000C
    rts
L_1DB3:
    lda #$10
    bne L_1DB9
L_1DB7:
    lda #$0D
L_1DB9:
    sta D_000B
    sec
    bcs L_1DAE
Clamp:
    rts
L_1DBF:
    lda D_001B
L_1DC1:
    ldx #$23
L_1DC3:
    dex
    bne L_1DC3
    ldx #$26
    nop
    sec
    sbc #$01
    bne L_1DC3
    nop
    rts
L_1DD0:
    tay
L_1DD1:
    lda #$32
    jsr L_1DC1
    dey
    bne L_1DD1
    rts
L_1DDA:
    lda #$05
    sta D_006F
    clc
    jsr L_1DFE
    bcs L_1DFD
    jsr L_1E02
    bcs L_1DFD
    lda #$00
    sta D_005C
    sta D_005D
L_1DEF:
    jsr L_1DFE
    bcs L_1DFD
    jsr L_1E02
    bcs L_1DFD
    dec D_006F
    bpl L_1DEF
L_1DFD:
    rts
L_1DFE:
    bit D_0045
    bvc L_1E06
L_1E02:
    bit D_0046
    bvs L_1E06
L_1E06:
    ldy #$00
    ldx #$A0
L_1E0A:
    dey
    bne L_1E12
    dex
    bne L_1E14
    sec
    rts
L_1E12:
    nop
    nop
L_1E14:
    inc D_005C
    bne L_1E1C
    inc D_005D
    bne L_1E1E
L_1E1C:
    pha
    pla
L_1E1E:
    lda WriteModeOff
    bvc L_1E27
    bpl L_1E29
    nop
L_1E26:
    rts
L_1E27:
    bpl L_1E26
L_1E29:
    bcc L_1E0A
L_1E2B:
    lda #$05
    sta D_006E
    lda #$00
    beq L_1E39
L_1E33:
    lda #$01
    sta D_006E
    lda #$14
L_1E39:
    sta D_0043
    lda D_0023
    asl a
    tay
    lda D_005D
    cmp (D_0043),y
    bcc L_1E66
    bne L_1E51
    iny
    lda D_005C
    cmp (D_0043),y
    bcc L_1E66
    beq L_1E64
    clc
L_1E51:
    tya
    adc #$09
    tay
    lda (D_0043),y
    cmp D_005D
    bcc L_1E72
    bne L_1E64
    iny
    lda (D_0043),y
    cmp D_005C
    bcc L_1E72
L_1E64:
    clc
    rts
L_1E66:
    ldy D_0023
    lda D_0010,y
    adc D_006E
    sta D_0010,y
    sec
    rts
L_1E72:
    ldy D_0023
    lda D_0010,y
    sec
    sbc D_006E
    sta D_0010,y
    sec
    rts
; Calibrates the drive's speed. Sun Remarketing's ROM puts a shorter routine in its place.
CalibrateSpeed:
.if SUN_800K
    jsr L_131C
    lda Phase2On
    lda Phase1Off
SunWait:
    ldx SenseModeOn
    lda WriteModeOff
    ldx SenseModeOff
    asl a
    bcs SunWait
    rts
    .res $1EC4 - *, $00
.else
    lda #$11
    sta D_0044
    jsr L_1367
    jsr L_1DDA
    bcs L_1EC1
    jsr L_1E2B
    bcc L_1EC3
    lda #$65
    sta D_0029
L_1E94:
    dec D_0029
    beq L_1EC1
    jsr L_13AD
    lda D_0015
    jsr L_1DD0
    jsr L_1DDA
    bcs L_1EC1
    jsr L_1E2B
    bcs L_1E94
L_1EAA:
    sec
    dec D_0029
    beq L_1EC1
    jsr L_1E33
    bcc L_1EC3
    jsr L_13AD
    lda D_0015
    jsr L_1DD0
    jsr L_1DDA
    bcc L_1EAA
L_1EC1:
    lda #$1B
L_1EC3:
    rts
.endif

; Unused, zero up to the mark.
    .res $1FF3 - *, $00

;; Apple's mark, "C83APPLE", and an L. Its last two bytes, the E and the L, are where the NMI vector would be, but the
;; 6504 has no NMI.
ApplesMark:
    .byte "C83APPLEL"
.assert * = $1FFC, "The mark ends at the reset vector."

;; The reset vector. The IRQ vector points into the zero filler: nothing requests the 6504's IRQ.
Vectors:
    .word Reset
    .word $FF46
