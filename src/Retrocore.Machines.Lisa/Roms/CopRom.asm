; retrocore: style=strict
;; LISA COP421 ROM (341-0064A, $000-$3FF)
;;
;; The firmware of the Lisa's two COP421 microcontrollers, the same 1K in each: on the keyboard it scans the keys and
;; sends their codes, and on the I/O board it keeps the clock, reads the mouse, watches the power switch and passes
;; the keyboard's codes to the 68000. Cop421.asm defines the instructions.
;;
;; Most labels are still the addresses the disassembler gave them. D_030 is the table of the one JID, at $0A2: the
;; low bytes of the addresses it jumps to, by the digit in M.
;;
;; Maintained by hand. LisaChipSourceTests check that it assembles byte-identically to the ROM (MAME's 341-0064a.u9f).

.include "Cop421.asm"

.org $000

Reset:
    clra
    ogi $F
    rc
    jsr L_3EC
    skc
    jp L_00C
    rc
    xas
    sc
    jp L_00D
L_00C:
    xas
L_00D:
    ske
    jmp L_2F8
    jsr L_256
    skc
    jp L_019
    jsrp L_08C
    lbi 2, $E
    stii $F
    stii $E
    jsrp L_08F
L_019:
    jsr L_040
    jsr L_1FA
    jsr L_077
    jsr L_040
    jsr L_124
    jsr L_040
    skt
    jp L_02B
    jsr L_27B
    jsr L_1BE
L_02B:
    jsr L_0FF
    jp L_019
    jmp L_019
D_030:
    .byte L_073 & $FF
    .byte L_061 & $FF
    .byte L_069 & $FF
    .byte L_073 & $FF
    .byte L_069 & $FF
    .byte L_073 & $FF
    .byte L_073 & $FF
    .byte L_061 & $FF
    .byte L_061 & $FF
    .byte L_073 & $FF
    .byte L_073 & $FF
    .byte L_069 & $FF
    .byte L_073 & $FF
    .byte L_069 & $FF
    .byte L_061 & $FF
    .byte L_073 & $FF
L_040:
    lbi 0, $9
    obd
    ing
    lbi 3, $C
    x 0
    rmb 2
    rmb 3
    skmbz 0
    aisc $4
    skmbz 1
    aisc $8
    lbi 2, $2
    jsrp L_09F
    lbi 0, $B
    obd
    ing
    lbi 3, $D
    x 0
    rmb 2
    rmb 3
    skmbz 0
    aisc $4
    skmbz 1
    aisc $8
    lbi 3, $2
    jsrp L_09F
    ret
L_061:
    xds 0
    sc
L_063:
    clra
    asc
    jp L_06F
    xds 0
    jp L_063
    jp L_070
L_069:
    xds 0
    rc
L_06B:
    clra
    aisc $F
    asc
    jp L_074
L_06F:
    x 0
L_070:
    lbi 2, $6
    rmb 3
L_073:
    ret
L_074:
    xds 0
    jp L_06B
    jp L_070
L_077:
    skgbz 2
    ret
    jsrp L_0A3
    skgbz 2
    ret
    jmp L_253
L_080:
    xad 2, $9
    aisc $1
    nop
    aisc $F
    jp L_089
    xad 2, $9
    jp L_0DB
L_089:
    xad 2, $9
L_08B:
    jp L_0DF
L_08C:
    lbi 2, $E
    stii $8
    stii $0
L_08F:
    lbi 3, $9
    skmbz 0
    jp L_0CD
    smb 0
    lbi 2, $E
    xis 0
L_095:
    camq
    lei $5
    lei $D
    lei $1
L_09D:
    nop
L_09E:
    ret
L_09F:
    x 0
    clra
    aisc $3
    jid
L_0A3:
    skt
    jp L_0A3
    jmp L_27B
L_0A7:
    lbi 3, $E
    stii $8
    stii $0
L_0AA:
    lbi 3, $E
L_0AB:
    skgbz 0
    jp L_0AB
L_0AE:
    skgbz 0
    jp L_0B2
    jp L_0AE
L_0B2:
    skgbz 0
    jp L_0DD
L_0B5:
    sc
    xas
L_0B7:
    rc
    skmbz 0
    sc
    xas
    rc
    skmbz 1
    sc
    xas
    rc
    skmbz 2
    sc
    xas
    rc
    skmbz 3
    sc
    xas
    x 0
    xis 0
    jp L_0B7
    rc
    xas
    ret
L_0CD:
    smb 2
    lbi 2, $C
    ld 0
    aisc $2
    nop
    x 0
    ld 0
    lbi 0, $0
    cab
    ldd 2, $E
    xis 0
    ldd 2, $F
L_0DB:
    x 0
    ret
L_0DD:
    jmp L_0B5
L_0DF:
    xor
    xad 2, $D
    ldd 2, $D
    x 0
    xad 2, $C
    ing
    ske
    jp L_0F7
    clra
L_0EC:
    aisc $1
    jp L_0EC
    ing
    ske
    jp L_0F7
    ldd 2, $C
    x 0
    clra
    retsk
L_0F7:
    x 0
    ldd 2, $C
    xor
    x 0
    ldd 2, $C
    ret
L_0FF:
    lei $0
    lbi 3, $9
    skmbz 0
    skmbz 3
    ret
    rc
    xas
    aisc $F
    jp L_10A
    ret
L_10A:
    skmbz 2
    jp L_114
    rmb 0
    clra
    xad 2, $4
    aisc $1
    ret
    jmp L_239
L_114:
    lbi 2, $D
    ld 0
    aisc $2
    nop
    xds 0
    ldd 2, $D
    ske
    jp L_11F
    lbi 3, $9
    rmb 2
L_11F:
    lbi 0, $0
    cab
    xis 0
    jmp L_095
L_124:
    lbi 3, $F
    obd
    lbi 3, $9
    skmbz 2
    jp L_12B
    jp L_133
L_12B:
    ldd 2, $C
    lbi 2, $D
    sc
    casc
    nop
    aisc $8
    ret
L_133:
    skgbz 0
    jp L_138
    jmp L_183
L_138:
    ldd 3, $8
    aisc $1
    jmp L_18D
    lei $1
    sc
    lbi 3, $E
    xas
    ldd 3, $3
    xis 0
    rc
    xas
    ldd 3, $4
    x 0
    lbi 2, $E
    skgbz 0
    jp L_17D
L_14E:
    smb 0
    skgbz 0
    rmb 0
    smb 1
    skgbz 0
    rmb 1
    smb 2
    skgbz 0
    rmb 2
    smb 3
    skgbz 0
    rmb 3
    x 0
    xis 0
    jp L_14E
    lbi 3, $5
    skgbz 0
    jp L_168
    jmp L_183
L_168:
    skmbz 3
    jp L_16D
L_16A:
    jsrp L_08F
    jmp L_133
L_16D:
    ldd 2, $E
    ske
    jp L_16A
    lbi 2, $F
    ldd 3, $6
    ske
    jp L_16A
    jsrp L_0A3
    ogi $B
    jsrp L_0A3
    ogi $F
    ret
L_17D:
    lbi 3, $E
    skgbz 0
    jp L_182
    jsrp L_0B5
L_182:
    jp L_18D
L_183:
    clra
    xad 3, $8
    aisc $1
    jp L_18D
    jsrp L_08C
    lbi 2, $E
    stii $F
    stii $D
    jsrp L_08F
L_18D:
    lbi 2, $F
    stii $5
    lbi 2, $9
L_190:
    skgbz 1
    jp L_1A0
L_193:
    skmbz 0
    jp L_197
    rmb 1
    jp L_1AC
L_197:
    skmbz 1
    jp L_19E
    rmb 0
    lbi 2, $E
    stii $8
    jmp L_08F
L_19E:
    rmb 1
    jp L_1AC
L_1A0:
    skmbz 0
    jp L_1AB
    skmbz 1
    jp L_1A6
    smb 1
    jp L_1AC
L_1A6:
    smb 0
    lbi 2, $E
    stii $0
    jmp L_08F
L_1AB:
    smb 1
L_1AC:
    lbi 2, $F
    skmbz 1
    jp L_1B8
    stii $6
    lbi 2, $D
    obd
    lbi 2, $A
    skgbz 0
    jp L_1A0
    jp L_193
L_1B8:
    skmbz 0
    jmp L_26E
    stii $7
    lbi 2, $B
    jp L_190
L_1BE:
    lbi 3, $7
    skmbz 3
    jp L_1C3
    ret
L_1C3:
    lbi 2, $6
    skmbz 3
    ret
    ld 0
    aisc $F
    jp L_1CC
    x 0
    ret
L_1CC:
    lbi 3, $9
    skmbz 0
    ret
    ldd 3, $7
    xad 2, $6
    lbi 2, $E
    stii $0
    stii $0
    jsrp L_08F
    lbi 2, $0
    jsr L_1DB
    lbi 3, $0
L_1DB:
    ld 0
    stii $0
    xad 2, $E
    ld 0
    stii $0
    xad 2, $F
    jmp L_08F
L_1E5:
    lbi 0, $0
L_1E6:
    skt
    jp L_1E6
    ld 1
    aisc $1
    sc
    ld 3
    aisc $1
    sc
    ld 1
    aisc $F
    jp L_1F2
    sc
L_1F2:
    ld 0
    aisc $F
    jp L_1F6
    sc
L_1F6:
    ld 0
    xis 3
    jp L_1E6
    ret
L_1FA:
    lbi 0, $1
    obd
    lbi 3, $9
    obd
    lbi 3, $A
    inl
    skmbz 3
    ret
    x 0
    aisc $D
    jp L_20F
    aisc $3
L_20A:
    cab
    ldd 3, $A
    x 0
    ret
L_20F:
    aisc $1
    jp L_21B
    xis 0
    x 0
    skmbz 2
    jp L_217
    jmp L_256
L_217:
    lbi 2, $3
    stii $F
    ret
L_21B:
    aisc $1
    jp L_233
    lbi 3, $B
    skmbz 3
    jp L_221
    ret
L_221:
    lbi 2, $3
    ld 0
    aisc $F
    nop
    x 3
    jp L_20A
L_228:
    lbi 2, $4
    stii $F
    ret
L_22C:
    rmb 3
    aisc $1
    jmp L_10A
    smb 3
    smb 0
    ret
L_233:
    ld 0
    lbi 3, $9
    aisc $E
    jp L_22C
    skmbz 0
    jp L_228
L_239:
    jsrp L_08C
    lbi 2, $E
    stii $E
    ldd 1, $A
    x 0
    jsrp L_08F
    lbi 3, $A
    stii $B
L_242:
    lbi 3, $A
    ld 0
    aisc $E
    ret
    x 0
    ld 0
    lbi 1, $0
    cab
    ld 0
    xds 0
    xad 2, $E
    ld 0
    xad 2, $F
    jsrp L_08F
    jp L_242
L_253:
    skgbz 2
    ret
L_256:
    lbi 3, $9
    smb 3
    smb 0
    jsrp L_0A3
    lbi 0, $0
    obd
L_25D:
    jsrp L_0A3
    skgbz 3
    jp L_25D
    jsrp L_0A3
    skgbz 3
    jp L_25D
    lbi 2, $9
    stii $3
    stii $3
    stii $3
    lbi 3, $B
    smb 2
    obd
    jp L_276
L_26E:
    skgbz 3
    ret
    jsrp L_08C
    lbi 2, $E
    stii $F
    stii $B
    jsrp L_08F
L_276:
    skgbz 3
    ret
    jsrp L_0A3
    jp L_276
L_27B:
    lbi 2, $7
    ld 0
    aisc $1
    jp L_2A6
    stii $4
    ld 0
    aisc $1
    jp L_2A6
    stii $E
    ldd 3, $8
    aisc $1
    xad 3, $8
    lbi 3, $B
    skmbz 0
    jp L_290
    skmbz 1
    jp L_290
    jp L_2A7
L_290:
    lbi 1, $0
    jsr L_2D7
    jp L_2A7
    lbi 3, $B
    skmbz 1
    jmp L_2E0
L_298:
    lbi 1, $1
    jsr L_2D7
    jp L_2A7
    aisc $B
    jp L_2A4
    xis 0
    jsr L_2D7
    jp L_2A7
    aisc $B
L_2A4:
    aisc $6
    jp L_2A8
L_2A6:
    x 0
L_2A7:
    ret
L_2A8:
    xis 0
    jsr L_2D7
    jp L_2AE
    aisc $1
    jp L_2A6
L_2AE:
    ldd 1, $6
    aisc $E
    ret
    ld 0
    aisc $C
    ret
    stii $0
    stii $0
    jsr L_2D7
    jp L_2BE
L_2BA:
    jsr L_2D7
    ret
    jp L_2BA
L_2BE:
    ldd 1, $9
    aisc $D
    ret
    ldd 1, $8
    aisc $A
    ret
    ld 0
    lbi 1, $A
    skmbz 0
    jp L_2CB
    skmbz 1
L_2CB:
    aisc $1
    aisc $9
    ret
    lbi 1, $7
    stii $1
    stii $0
    stii $0
    ld 0
    aisc $1
    nop
    jp L_2DB
L_2D7:
    ld 0
    aisc $7
    aisc $A
    jp L_2DD
L_2DB:
    x 0
    ret
L_2DD:
    xis 0
    ld 0
    retsk
L_2E0:
    lbi 1, $B
    rc
L_2E2:
    clra
    aisc $F
    asc
    jp L_2E9
    x 0
    jmp L_298
L_2E9:
    xis 0
    jp L_2E2
    lbi 3, $B
    rmb 1
    skmbz 0
    obd
    smb 0
    jsrp L_08C
    lbi 2, $E
    stii $F
    stii $C
    jsrp L_08F
    jmp L_298
L_2F8:
    lei $9
    skgbz 3
    jmp L_305
    lbi 0, $0
    inl
    lbi 3, $0
    cab
    jmp L_3F9
L_305:
    skc
    jp L_30C
    jsrp L_0A7
    lbi 3, $E
    stii $F
    stii $F
    jsrp L_0AA
L_30C:
    rc
    stii $F
    obd
    stii $F
    obd
    xas
    lbi 2, $A
    x 0
    jsrp L_0A7
    lbi 2, $A
    clra
    ske
    jp L_321
    lbi 3, $E
    inl
    xad 3, $F
    jp L_326
L_321:
    aisc $1
    x 0
    lbi 3, $E
    stii $D
    x 0
L_326:
    jsrp L_0AA
    lei $1
L_329:
    lbi 0, $F
    sc
    xas
L_32C:
    obd
    ing
    ske
    jmp L_37D
L_333:
    xds 0
    jp L_32C
    skc
    jp L_329
    rc
    xas
    skt
    jmp L_349
    lbi 2, $9
    ld 0
    aisc $1
    xis 0
    lbi 2, $A
    skmbz 0
    jp L_344
    jp L_349
L_344:
    lbi 2, $B
    ld 0
    aisc $F
    jp L_34C
    x 0
L_349:
    lbi 1, $F
    jmp L_32C
L_34C:
    x 0
    lei $D
L_34F:
    skgbz 0
    jp L_34F
L_352:
    skgbz 0
    jp L_356
    jp L_352
L_356:
    skgbz 0
    jsrp L_09D
    jsrp L_09E
    jsrp L_09D
    sc
    xas
    jsrp L_09E
    rc
    xas
    jsrp L_09D
    lbi 2, $E
L_362:
    rmb 0
    skgbz 0
    smb 0
    rmb 1
    skgbz 0
    smb 1
    rmb 2
    skgbz 0
    smb 2
    rmb 3
    skgbz 0
    smb 3
    x 0
    xis 0
    jp L_362
    lei $5
    lbi 2, $E
    ldd 2, $F
    camq
    jp L_349
L_37D:
    xor
    x 0
    skmbz 0
    jp L_389
L_381:
    skmbz 1
    jp L_394
L_383:
    skmbz 2
    jp L_3A1
L_385:
    skmbz 3
    jp L_3B0
L_387:
    jmp L_333
L_389:
    x 0
    skmbz 0
    jp L_390
    jsrp L_080
    jp L_381
    smb 0
    jp L_3A8
L_390:
    jsrp L_08B
    jp L_381
    rmb 0
    jp L_3AE
L_394:
    x 0
    skmbz 1
    jp L_39C
    jsrp L_080
    jp L_383
    smb 1
    aisc $2
    jp L_3A8
L_39C:
    jsrp L_08B
    jp L_383
    rmb 1
    aisc $2
    jp L_3AE
L_3A1:
    x 0
    skmbz 2
    jp L_3AA
    jsrp L_080
    jp L_385
    smb 2
    aisc $4
L_3A8:
    jmp L_3D2
L_3AA:
    jsrp L_08B
    jp L_385
    rmb 2
    aisc $4
L_3AE:
    jmp L_3CB
L_3B0:
    x 0
    skmbz 3
    jmp L_3C6
    skc
    jp L_3B7
    jp L_3BD
L_3B7:
    skmbz 3
    jp L_3BA
    jp L_3BD
L_3BA:
    skmbz 2
    jmp L_3C0
L_3BD:
    jsrp L_080
    jp L_387
    jp L_3C3
L_3C0:
    jsrp L_08B
    jmp L_387
L_3C3:
    smb 3
    aisc $6
    jp L_3D2
L_3C6:
    jsrp L_08B
    jmp L_387
    rmb 3
    aisc $6
L_3CB:
    xad 2, $9
    clra
    aisc $7
    xad 2, $9
    aisc $8
L_3D2:
    skc
    aisc $1
    xad 3, $E
    cba
    xad 3, $F
    rc
    xas
    lbi 2, $A
    skmbz 0
    jp L_3E5
    lei $9
    jsrp L_0AA
    lei $1
    jmp L_329
L_3E5:
    lei $D
    jsrp L_0AA
    lei $5
    jmp L_329
L_3EC:
    lbi 0, $0
L_3ED:
    clra
    aisc $F
    x 0
    ld 1
    x 3
    clra
    x 1
    clra
    xis 3
    jp L_3ED
    jmp L_1E5
L_3F9:
    ldd 0, $0
    x 0
    lbi 3, $0
    jsrp L_0AB
    lei $0
