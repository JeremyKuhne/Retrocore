; retrocore: style=strict
; FILESTUF: `CREATE`. The rest of Apple's file, the other file commands and the plumbing of record files, is in
; CreateFile.asm, SaveLoad.asm, FileCommands.asm, ProgramLength.asm, RecordLength.asm, Records.asm, SosErrors.asm,
; FileInformation.asm and RecordPositions.asm, in that order. The versions before 1.23 have SaveLoad11.asm in place of
; SaveLoad.asm and ProgramLength.asm.
;
; Each definition keeps the name Apple's Business BASIC 1.3 listing gives it in its `Also:` (BB13).

; ---------------------------------------------------------------------------------------------------------------------
; `CREATE`
; ---------------------------------------------------------------------------------------------------------------------

; Statements: `CREATE`.
.scope Statements continued

;; `CREATE`: makes a file; `CREATE name, CATALOG|TEXT|DATA [, size]`.
;;
;; `TEXT` makes a text file and `DATA` a BASIC data file, the size giving the record length, kept as the auxiliary
;; type (<Files::DEFAULT_RECORD_LENGTH> when it is left out). `CATALOG` makes a subdirectory, the size giving its first
;; end of file as well. A missing or different word is a syntax error.
;; See: <Files::TakeRecordLength>, <Files::CreateWithOptions>
;; Also: CREATE (BB13)
.proc Create
    ;; The file type X holds until a word gives one.
    NO_TYPE = $FF

    jsr Files::TakeName
    jsr CheckComma
    ldy #Files::STORAGE_FILE
    ldx #NO_TYPE
    cmp #TOKEN_CATALOG
    bne NotCatalog
    ldx #Files::FILE_TYPE_DIRECTORY
    ldy #Files::STORAGE_SUBDIRECTORY

    ;; Takes `TEXT`.
    ;; Also: CR1 (BB13)
    NotCatalog:
    cmp #TOKEN_TEXT
    bne NotText
    ldx #FILE_TYPE_TEXT

    ;; Takes `DATA`.
    ;; Also: CR2 (BB13)
    NotText:
    cmp #TOKEN_DATA
    bne CheckWord
    ldx #FILE_TYPE_BASIC_DATA

    ;; Ends the statement with a syntax error unless a word gave a type, then takes the size and makes the file.
    ;; Also: CR3 (BB13)
    CheckWord:
    txa
    bmi ToSyntaxError                       ; none of the three
    sty SosCalls::NewFileStorageType
    sta SosCalls::NewFileType
    jsr GetNextCharacter
    jsr Files::TakeRecordLength
    lda SosCalls::NewFileStorageType        ; a subdirectory: the size is its end of file
.if VERSION < 123
    beq ToCreateFile
.else
    beq Files::CreateFile
.endif
    lda SosCalls::NewFileAuxType
    sta SosCalls::NewFileEnd
    lda SosCalls::NewFileAuxType+1
    sta SosCalls::NewFileEnd+1
    jmp Files::CreateWithOptions
.if VERSION < 123

    ;; Makes an ordinary file.
    ToCreateFile:
    jmp Files::CreateFile
.endif

    ;; Ends the statement with a syntax error.
    ;; Also: CRSNR (BB13)
    ToSyntaxError:
    jmp SyntaxError
.endproc

.endscope
