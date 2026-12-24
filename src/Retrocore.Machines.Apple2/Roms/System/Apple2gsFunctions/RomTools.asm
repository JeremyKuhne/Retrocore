; retrocore: style=strict
;; Finds a ROM card's Toolbox, $A684-$A6A7, for <RomToolsVector>.

;; The ROM's signature, in a card at $F80000: `RomToolsName`.
RomToolsSignature = $F80000

;; Where the version word of a ROM's tools is.
RomToolsVersion = $F80008

;; The routine that starts a ROM's tools.
RomToolsStart = $F80020

.if ROM_VERSION != 0
;; Starts the tools of a ROM in bank $F8 that begins with <RomToolsName>.
;; Out: A = the word at $F80008 when there is such a ROM, carry = set when there is none, else as its routine leaves it
.proc FindRomTools
    .a16
    .i16
    ldx #ROM_TOOLS_NAME_LENGTH - 2

    ;; Compares two characters.
    CompareWord:
    lda l:RomToolsSignature,x
    cmp l:FIRMWARE_BANK + RomToolsName,x
    bne NotFound
    dex
    dex
    bpl CompareWord
    jsl RomToolsStart
    lda RomToolsVersion
    rtl

    ;; No such ROM.
    NotFound:
    sec
    rtl
    .a8
    .i8
.endproc

;; What a ROM with tools starts with.
RomToolsName:
    .byte "ROMTOOLS"
ROM_TOOLS_NAME_LENGTH = * - RomToolsName
.endif
