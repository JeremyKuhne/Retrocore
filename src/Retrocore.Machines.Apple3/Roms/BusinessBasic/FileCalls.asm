; retrocore: style=strict
; Making SOS's file calls: their numbers and parameter counts, and 1.3's program prefix.

.scope SosCalls continued

;; Gets a file's information into <SosCalls::FileAccess>, after <Files::PrepareGetFileInfo> sets the call up.
;; See: <Files::PrepareGetFileInfo>, <SosCalls::MakeFileCall>
;; Also: GETFI (BB13)
.proc GetFileInfo
    jsr Files::PrepareGetFileInfo
    ; Falls into SosCalls::MakeFileCall.
.endproc

;; Makes a file call from <SosCalls::Parameters>, ending the statement with the error, if any.
;; In: Y = the call's index in <SosCalls::CallNumbers>, such as <SosCalls::CALL_OPEN>
;; See: <SosCalls::SetUp>, <SosCalls::Call>
;; Also: SETGO (BB13)
.proc MakeFileCall
    jsr SetUp
    jsr Call
    beq SetUp::Done
    jmp ReportSosError
.endproc

;; Sets <SosCalls::Call> up for a file call: its number, and its parameter count in <SosCalls::Parameters>.
;; In: Y = the call's index in <SosCalls::CallNumbers>, such as <SosCalls::CALL_OPEN>
;; Keeps: X, Y
;; Entry: Done = returns, for <SosCalls::MakeFileCall> when the call worked
;; Also: SETUP (BB13)
.proc SetUp
    lda a:CallNumbers,Y
    sta Call::Number
    lda #<(Parameters)
    sta Call::Number+1
    lda #>(Parameters)
    sta Call::Number+2
    lda a:ParameterCounts,Y
    sta Parameters

    ;; Returns.
    ;; Also: NOWRTS (BB13)
    Done:
    rts
.endproc

; The file calls' indexes in CallNumbers and ParameterCounts.

;; `CREATE`'s index.
;; Also: CRT (BB13)
CALL_CREATE = 0

;; `DESTROY`'s index.
;; Also: DST (BB13)
CALL_DESTROY = CALL_CREATE+1

;; `RENAME`'s index.
;; Also: RNM (BB13)
CALL_RENAME = CALL_DESTROY+1

;; SET_FILE_INFO's index.
;; Also: SFI (BB13)
CALL_SET_FILE_INFO = CALL_RENAME+1

;; `GET_FILE_INFO`'s index.
;; Also: GFI (BB13)
CALL_GET_FILE_INFO = CALL_SET_FILE_INFO+1

;; `OPEN`'s index.
;; Also: OPN (BB13)
CALL_OPEN = CALL_GET_FILE_INFO+1

;; NEWLINE's index.
;; Also: NWL (BB13)
CALL_NEWLINE = CALL_OPEN+1

;; `READ`'s index.
;; Also: RED (BB13)
CALL_READ = CALL_NEWLINE+1

;; `WRITE`'s index.
;; Also: WRT (BB13)
CALL_WRITE = CALL_READ+1

;; `CLOSE`'s index.
;; Also: CLS (BB13)
CALL_CLOSE = CALL_WRITE+1

;; SET_MARK's index.
;; Also: STM (BB13)
CALL_SET_MARK = CALL_CLOSE+1

;; GET_MARK's index.
;; Also: GTM (BB13)
CALL_GET_MARK = CALL_SET_MARK+1

;; `RELEASE_SEG`'s index.
;; Also: RLS (BB13)
CALL_RELEASE_SEG = CALL_GET_MARK+1

;; `FIND_SEG`'s index.
;; Also: FND (BB13)
CALL_FIND_SEG = CALL_RELEASE_SEG+1

;; `SET_EOF`'s index.
;; Also: STE (BB13)
CALL_SET_EOF = CALL_FIND_SEG+1

;; The joystick call's index.
;; Also: PDL (BB13)
CALL_JOYSTICK = CALL_SET_EOF+1

;; One entry of <SosCalls::CallNumbers>: a file call's SOS call number, at its index.
;; Parameters:
;;   index = the call's index, such as <SosCalls::CALL_OPEN>
;;   number = the SOS call number
.macro SosCallNumber index, number
    .assert * - CallNumbers = index, "A call number is at its call's index."
    .byte number
.endmacro

;; One entry of <SosCalls::ParameterCounts>: a file call's parameter count, at its index.
;; Parameters:
;;   index = the call's index, such as <SosCalls::CALL_OPEN>
;;   count = the call's parameter count
.macro SosParameterCount index, count
    .assert * - ParameterCounts = index, "A parameter count is at its call's index."
    .byte count
.endmacro

;; The SOS call number of each file call, by its index.
;; See: <SosCalls::ParameterCounts>, <SosCalls::SetUp>
;; Also: SCNUMT (BB13)
CallNumbers:
    SosCallNumber CALL_CREATE, SOS_CREATE
    SosCallNumber CALL_DESTROY, SOS_DESTROY
    SosCallNumber CALL_RENAME, SOS_RENAME
    SosCallNumber CALL_SET_FILE_INFO, SOS_SET_FILE_INFO
    SosCallNumber CALL_GET_FILE_INFO, SOS_GET_FILE_INFO
    SosCallNumber CALL_OPEN, SOS_OPEN
    SosCallNumber CALL_NEWLINE, SOS_NEWLINE
    SosCallNumber CALL_READ, SOS_READ
    SosCallNumber CALL_WRITE, SOS_WRITE
    SosCallNumber CALL_CLOSE, SOS_CLOSE
    SosCallNumber CALL_SET_MARK, SOS_SET_MARK
    SosCallNumber CALL_GET_MARK, SOS_GET_MARK
    SosCallNumber CALL_RELEASE_SEG, SOS_RELEASE_SEGMENT
    SosCallNumber CALL_FIND_SEG, SOS_FIND_SEGMENT
    SosCallNumber CALL_SET_EOF, SOS_SET_EOF
    SosCallNumber CALL_JOYSTICK, SOS_JOYSTICK

;; The parameter count of each file call, in <SosCalls::CallNumbers>'s order.
;; Also: PCNTT (BB13)
ParameterCounts:
    SosParameterCount CALL_CREATE, CREATE_COUNT
    SosParameterCount CALL_DESTROY, DESTROY_COUNT
    SosParameterCount CALL_RENAME, RENAME_COUNT
    SosParameterCount CALL_SET_FILE_INFO, FILE_INFO_COUNT
    SosParameterCount CALL_GET_FILE_INFO, FILE_INFO_COUNT
    SosParameterCount CALL_OPEN, OPEN_COUNT
    SosParameterCount CALL_NEWLINE, NEWLINE_COUNT
    SosParameterCount CALL_READ, READ_COUNT
    SosParameterCount CALL_WRITE, WRITE_COUNT
    SosParameterCount CALL_CLOSE, CLOSE_COUNT
    SosParameterCount CALL_SET_MARK, SET_MARK_COUNT
    SosParameterCount CALL_GET_MARK, GET_MARK_COUNT
    SosParameterCount CALL_RELEASE_SEG, RELEASE_SEG_COUNT
    SosParameterCount CALL_FIND_SEG, FIND_SEG_COUNT
    SosParameterCount CALL_SET_EOF, SET_MARK_COUNT
    SosParameterCount CALL_JOYSTICK, JOYSTICK_COUNT

.endscope
.if VERSION >= 130

; ---------------------------------------------------------------------------------------------------------------------
; 1.3's program prefix
;
; With a program selector, a program runs with its own volume's prefix while BASIC's own files keep SOS's prefix.
; BASIC keeps both, in SosPrefix and ProgramPath, and sets the one each command needs.
; ---------------------------------------------------------------------------------------------------------------------

;; 1.3's two prefixes, SOS's own in <SosPrefix> and the program's in <ProgramPath>, and setting SOS's prefix to either.
.scope ProgramPrefix

;; GET_PREFIX's buffer length.
PATHNAME_LIMIT = 80

;; Strips the file name from <ProgramPath>, leaving the prefix up to its last slash.
;; Keeps: X
;; Entry: Done = returns, for the prefix routines' branches
;; Also: SPROGPFX (BB13)
.proc StripFileName
    ldy ProgramPath
    beq Done
    iny

    ;; Steps back to the last slash.
    ;; Also: PRGLP (BB13)
    FindSlash:
    dey
    lda ProgramPath,Y
    cmp #'/'
    bne FindSlash
    sty ProgramPath

    ;; Returns.
    ;; Also: PRGRTS (BB13)
    Done:
    rts
.endproc

;; Sets SOS's prefix back to BASIC's, from <SosPrefix>.
;; See: <ProgramPrefix::UseProgram>
;; Also: SETSOS (BB13)
.proc UseSos
    lda #<(SosPrefix)
    sta a:Pathname
    lda #>(SosPrefix)
    sta a:Pathname+1
    jmp Set
.endproc

;; Sets SOS's prefix to the program's, from <ProgramPath>; after `RUN` or `CHAIN`, it takes the new program's first.
;; See: <ProgramPrefix::UseSos>, <ProgramPrefix::TakeFromName>
;; Also: SETPROG (BB13)
.proc UseProgram
    lda ProgramLoading
    beq SetProgramPrefix                    ; no RUN or CHAIN: ProgramPath stands
    jsr TakeFromName

    ;; Points the call at <ProgramPath>.
    SetProgramPrefix:
    lda #<(ProgramPath)
    sta a:Pathname
    lda #>(ProgramPath)
    sta a:Pathname+1
    ; Falls into ProgramPrefix::Set.
.endproc

;; Sets SOS's prefix to the pathname <ProgramPrefix::Pathname> points to, ending the statement with an error if it
;; fails.
;; Entry: Failed = ends the statement with the SOS error in A
;; Also: SETPFX (BB13)
.proc Set
    brk
    .byte SOS_SET_PREFIX
    .word Parameters
    beq StripFileName::Done

    ;; Ends the statement with the prefix call's error.
    ;; Also: MPERR (BB13)
    Failed:
    jmp ReportSosError
.endproc

;; Copies SOS's prefix into <SosPrefix>, through <CatalogBuffer>.
;; Also: FILSOS (BB13)
.proc SaveSos
    brk
    .byte SOS_GET_PREFIX
    .word Functions::PrefixList
    bne Set::Failed
    ldy CatalogBuffer+1                     ; the prefix's length

    ;; Copies the prefix, with its length, last byte first.
    CopyPrefix:
    lda CatalogBuffer+1,Y
    sta SosPrefix,Y
    dey
    bpl CopyPrefix
    rts
.endproc

;; Takes the program's prefix from the name in <NameBuffer> when it is a full pathname (starting with `.` or `/`), then
;; marks `RUN`'s or `CHAIN`'s prefix as taken.
;; Also: FILPROG (BB13)
.proc TakeFromName
    lda NameBuffer+1
    cmp #'.'                                ; a device name
    beq CopyPathname
    cmp #'/'                                ; a volume name
    bne Taken

    ;; Copies the full pathname in <NameBuffer> into <ProgramPath> and strips its file name.
    ;; Also: FILPROG2 (BB13)
    CopyPathname:
    ldy NameBuffer

    ;; Copies a byte of the pathname, last first.
    CopyByte:
    lda NameBuffer,Y
    sta ProgramPath,Y
    dey
    bpl CopyByte
    jsr StripFileName

    ;; Clears <ProgramLoading>: the prefix is taken.
    ;; Also: FILPROG1 (BB13)
    Taken:
    lda #0
    sta ProgramLoading
    rts
.endproc

;; Copies SOS's prefix from <SosPrefix> to <ProgramPath>, for a program run without the selector.
;; Keeps: X
;; Also: COPYSOS (BB13)
.proc CopySosToProgram
    ldy SosPrefix

    ;; Copies a byte, last first.
    CopyByte:
    lda SosPrefix,Y
    sta ProgramPath,Y
    dey
    bpl CopyByte
    rts
.endproc

;; Makes <ProgramPath> name the volume rather than the device: sets it as SOS's prefix and reads the prefix back, which
;; SOS gives by volume name.
;; Also: CNVTPFX1 (BB13)
.proc ToVolumeName
    lda #<(ProgramPath)
    sta a:Pathname
    lda #>(ProgramPath)
    sta a:Pathname+1
    brk
    .byte SOS_SET_PREFIX
    .word Parameters
    lda #SosCalls::GET_PREFIX_COUNT
    sta a:Parameters
    brk
    .byte SOS_GET_PREFIX
    .word Parameters
    dec a:Parameters                        ; and SET_PREFIX's count again
    rts
.endproc

;; SET_PREFIX's and GET_PREFIX's parameter list, a <SosCalls::PrefixList>: the count, 1 for SET_PREFIX, 2 for
;; GET_PREFIX.
Parameters:
    .byte SosCalls::SET_PREFIX_COUNT

;; The pathname's address, for <ProgramPrefix::Set> and <ProgramPrefix::ToVolumeName>, then GET_PREFIX's buffer length.
;; Also: SHFTPFX (BB13)
Pathname:
    .word 0
    .byte PATHNAME_LIMIT

.assert Pathname = Parameters + SosCalls::PrefixList::PATHNAME, "Pathname is the prefix's address."

.endscope
.endif
