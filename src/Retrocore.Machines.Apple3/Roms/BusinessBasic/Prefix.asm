; retrocore: style=strict
; `PREFIX$`, as a function and as a statement, `TIME$`, `DATE$` and 1.3's `PROGPREFIX$`.

; Functions: `PREFIX$`, `TIME$` and `DATE$`.
.scope Functions continued

;; The `PREFIX$` function: SOS's prefix, as a string.
;; Out: FacMantissa3 = the temporary descriptor of the result
;; Errors: SOS's error from GET_PREFIX
;; Entry:
;;   MakeString = makes a string of the A characters at <CatalogBuffer>+2; <Functions::Date> branches here
;; See: <Statements::Prefix>, <Functions::PrefixList>
;; Also: PREFIXS (BB13)
.proc Prefix
    brk
    .byte SOS_GET_PREFIX
    .word PrefixList
    bne Statements::Prefix::ToSosError
    lda CatalogBuffer+1                     ; the prefix's length, then the prefix

    ;; Makes a string of the A characters at <CatalogBuffer>+2 and gives it as the result.
    ;; In: A = the length
    ;; Also: GOTITNOW (BB13)
    MakeString:
    tay
    lda #<(CatalogBuffer+2)
    sta StringPointer
    lda #>(CatalogBuffer+2)
    sta StringPointer+1
    lda #0
    sta StringPointerXByte
    jmp Strings::CopyText
.endproc

;; The `TIME$` function: the time from SOS's clock, as `HH:MM:SS`.
;;
;; SOS gives the date and time as `YYYYMMDDWHHMMSSmmm`; `TIME$` takes three pairs from the hour on, `DATE$` three pairs
;; from the year's last two digits on, putting the separator after each in place, in <CatalogBuffer>.
;; Out: FacMantissa3 = the temporary descriptor of the result
;; See: <Functions::Date>
;; Also: TIMES (BB13)
.proc Time
    lda #':'
    ldy #CLOCK_HOUR                         ; the hour's offset
    bne Date::ReadClock                     ; always
.endproc

;; The offset of the year's last two digits in SOS's date and time, `YYYYMMDDWHHMMSSmmm`.
CLOCK_YEAR = 2

;; The offset of the hour in SOS's date and time.
CLOCK_HOUR = 9

;; The length of `TIME$`'s and `DATE$`'s result: three pairs and the two separators between them.
CLOCK_LENGTH = 8

;; The `DATE$` function: the date from SOS's clock, as `YY/MM/DD`.
;; Out: FacMantissa3 = the temporary descriptor of the result
;; Entry:
;;   ReadClock = makes the string from offset Y with the separator in A; <Functions::Time> branches here
;; See: <Functions::Time>
;; Also: DATES (BB13)
.proc Date
    lda #'/'
    ldy #CLOCK_YEAR                         ; the year's last two digits

    ;; Reads SOS's clock and makes a string of three pairs of digits from offset Y, each followed by the separator in A,
    ;; keeping the first eight characters.
    ;; In: A = the separator, Y = the first pair's offset
    ;; Also: DATE01 (BB13)
    ReadClock:
    sta SavedY
    brk
    .byte SOS_GET_TIME
    .word TimeList
    lda #3
    sta KeptY                               ; three pairs
    ldx #0

    ;; Copies a pair down to X and adds the separator; X never passes Y, so the copy is safe in place.
    ;; Also: DATE02 (BB13)
    CopyPair:
    lda CatalogBuffer+2,Y
    sta CatalogBuffer+2,X
    inx
    iny
    lda CatalogBuffer+2,Y
    sta CatalogBuffer+2,X
    inx
    iny
    lda SavedY
    sta CatalogBuffer+2,X
    inx
    dec KeptY
    bne CopyPair
    lda #CLOCK_LENGTH                       ; the last separator dropped
    bne Prefix::MakeString                  ; always
.endproc

.endscope

; Statements: `PREFIX$ =`.
.scope Statements continued

;; The `PREFIX$` statement, `PREFIX$ = pathname`: sets SOS's prefix.
;;
;; In 1.3 it then copies the new prefix into `SosPrefix`, through `ProgramPrefix::SaveSos`.
;; Errors: SOS's error from SET_PREFIX
;; Entry:
;;   ToSosError = ends the statement with the SOS error in A; <Functions::Prefix> branches here
;; See: <Functions::Prefix>, <Statements::SetPrefixList>
;; Also: PREFIXSET (BB13)
.proc Prefix
    jsr CheckEquals
    jsr Files::TakeName
    brk
    .byte SOS_SET_PREFIX
    .word SetPrefixList
    bne ToSosError
    .if VERSION >= 130
    jsr ProgramPrefix::SaveSos
    .endif
    rts

    ;; Ends the statement with the SOS error.
    ;; Also: JSERROR (BB13)
    ToSosError:
    jmp ReportSosError
.endproc

.endscope
.if VERSION >= 130

; Functions: 1.3's `PROGPREFIX$`.
.scope Functions continued

;; 1.3's `PROGPREFIX$` function: the program's prefix, <ProgramPath>, as a string.
;; Out: FacMantissa3 = the temporary descriptor of the result
;; See: <Statements::ProgPrefix>
;; Also: PROGPFXS (BB13)
.proc ProgPrefix
    ldy ProgramPath                         ; the length, then the prefix
    lda #<(ProgramPath+1)
    sta StringPointer
    lda #>(ProgramPath+1)
    sta StringPointer+1
    lda #0
    sta StringPointerXByte
    jmp Strings::CopyText
.endproc

.endscope

; Statements: 1.3's `PROGPREFIX$ =`.
.scope Statements continued

;; 1.3's `PROGPREFIX$` statement, `PROGPREFIX$ = pathname`: sets the program's prefix to a full pathname (one starting
;; with `.` or `/`); a partial pathname leaves the program's prefix as it was.
;;
;; A slash is added at the end when the name has none, and the prefix names the volume rather than the device. SOS's
;; prefix is then set back to BASIC's.
;; See: <Functions::ProgPrefix>, <ProgramPrefix::TakeFromName>, <ProgramPrefix::ToVolumeName>, <ProgramPrefix::UseSos>
;; Also: PROGPFX (BB13)
.proc ProgPrefix
    jsr CheckEquals
    jsr Files::TakeName
    ldy NameBuffer
    lda NameBuffer,Y
    cmp #'/'
    beq EndsInSlash
    iny
    lda #'/'
    sta NameBuffer,Y
    sty NameBuffer

    ;; Keeps the name as the program's prefix, when it is a full pathname.
    ;; Also: PROGPFX1 (BB13)
    EndsInSlash:
    jsr ProgramPrefix::TakeFromName
    jsr ProgramPrefix::ToVolumeName
    jsr ProgramPrefix::UseSos               ; SOS's prefix back to BASIC's
    rts
.endproc

.endscope
.endif
