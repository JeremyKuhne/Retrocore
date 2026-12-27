; retrocore: style=strict

;; The texts of MSX-DOS2, in English and in Japanese. The Japanese ones are used while <KanjiRanges> says that the
;; screen shows Kanji.

;; Gives the text of an error, or without one what comes before the error's number.
;; In: A = the error, DE = the place for the text
;; Out: DE = the same, HL = the byte after the text's 0, A = 0, or the error if it has no text
.proc CopyErrorText
    LD HL,ErrorTexts
    CALL CopyText
    RET Z
    PUSH AF
    CP $40
    LD A,MESSAGE_SYSTEM_ERROR
    JR NC,Copy
    LD A,MESSAGE_USER_ERROR
    Copy:
    CALL CopyMessage
    POP AF
    RET
.endproc

;; Gives one of the texts of <Messages>.
;; In: A = its number, DE = the place for the text
;; Out: DE = the same, HL = the byte after the text's 0, A = 0
;; Keeps: BC
.proc CopyMessage
    LD HL,Messages
.endproc

;; Copies a text from a list. Each has its number, the number of its bytes, and the text with a 0 at its end. A number 0
;; ends the list, and the address of the same list in Japanese is before it.
;; In: A = the text's number, HL = the list, DE = the place for the text
;; Out: DE = the same, HL = the byte after the text's 0, A = 0, or the number if it isn't in the list
;; Keeps: BC
.proc CopyText
    PUSH BC
    PUSH DE
    LD E,A
    LD A,[KanjiRanges]
    OR A
    JR Z,NextText
    DEC HL
    LD A,[HL]
    DEC HL
    LD L,[HL]
    LD H,A
    NextText:
    LD A,[HL]
    OR A
    LD A,E
    JR Z,Finish
    SUB [HL]
    INC HL
    LD C,[HL]
    LD B,0
    INC HL
    JR Z,Found
    ADD HL,BC
    JR NextText
    Found:
    POP DE
    PUSH DE
    LDIR
    EX DE,HL
    Finish:
    POP DE
    POP BC
    OR A
    RET
.endproc

    ; The list in Japanese.
    .word JapaneseMessages
;; The texts that aren't errors, for <CopyText>: MESSAGE_ names of `Constants.asm`.
Messages:
    .byte MESSAGE_NO_MEMORY, 18, "Not enough memory", 0
    .byte MESSAGE_DRIVE, 14, "Drive name? (", 0
    .byte MESSAGE_DRIVES_END, 3, ") ", 0
    .byte MESSAGE_FORMAT_READY, 25, "Strike a key when ready ", 0
    .byte MESSAGE_ABORTED, 8, "Aborted", 0
    .byte MESSAGE_FORMATTED, 16, "Format complete", 0
    .byte MESSAGE_INSERT_DISK, 23, "Insert disk for drive ", 0
    .byte MESSAGE_DISK_END, 2, ":", 0
    .byte MESSAGE_DISK_READY, 29, "and strike a key when ready ", 0
    .byte MESSAGE_ERROR, 5, "*** ", 0
    .byte MESSAGE_SYSTEM_ERROR, 14, "System error ", 0
    .byte MESSAGE_USER_ERROR, 12, "User error ", 0
    .byte 0

    ; The list in Japanese.
    .word JapaneseErrorTexts
;; The texts of the errors, for <CopyText>: DOSERR_ names of `Functions.asm`, and two that nothing here uses, to ask for
;; the MSX-DOS2 disk.
ErrorTexts:
    .byte DOSERR_NCOMP, 18, "Incompatible disk", 0
    .byte DOSERR_WRERR, 12, "Write error", 0
    .byte DOSERR_DISK, 11, "Disk error", 0
    .byte DOSERR_NRDY, 10, "Not ready", 0
    .byte DOSERR_VERFY, 13, "Verify error", 0
    .byte DOSERR_DATA, 11, "Data error", 0
    .byte DOSERR_RNF, 17, "Sector not found", 0
    .byte DOSERR_WPROT, 21, "Write protected disk", 0
    .byte DOSERR_UFORM, 17, "Unformatted disk", 0
    .byte DOSERR_NDOS, 15, "Not a DOS disk", 0
    .byte DOSERR_WDISK, 11, "Wrong disk", 0
    .byte DOSERR_WFILE, 20, "Wrong disk for file", 0
    .byte DOSERR_SEEK, 11, "Seek error", 0
    .byte DOSERR_IFAT, 26, "Bad file allocation table", 0
    .byte DOSERR_IFORM, 25, "Cannot format this drive", 0
    .byte DOSERR_INTER, 15, "Internal error", 0
    .byte DOSERR_NORAM, 18, "Not enough memory", 0
    .byte DOSERR_IBDOS, 21, "Invalid MSX-DOS call", 0
    .byte DOSERR_IDRV, 14, "Invalid drive", 0
    .byte DOSERR_IFNM, 17, "Invalid filename", 0
    .byte DOSERR_IPATH, 17, "Invalid pathname", 0
    .byte DOSERR_PLONG, 18, "Pathname too long", 0
    .byte DOSERR_NOFIL, 15, "File not found", 0
    .byte DOSERR_NODIR, 20, "Directory not found", 0
    .byte DOSERR_DRFUL, 20, "Root directory full", 0
    .byte DOSERR_DKFUL, 10, "Disk full", 0
    .byte DOSERR_DUPF, 19, "Duplicate filename", 0
    .byte DOSERR_DIRE, 23, "Invalid directory move", 0
    .byte DOSERR_FILRO, 15, "Read only file", 0
    .byte DOSERR_DIRNE, 20, "Directory not empty", 0
    .byte DOSERR_IATTR, 19, "Invalid attributes", 0
    .byte DOSERR_DOT, 26, "Invalid . or .. operation", 0
    .byte DOSERR_SYSX, 19, "System file exists", 0
    .byte DOSERR_DIRX, 17, "Directory exists", 0
    .byte DOSERR_FILEX, 12, "File exists", 0
    .byte DOSERR_FOPEN, 23, "File is already in use", 0
    .byte DOSERR_OV64K, 26, "Cannot transfer above 64k", 0
    .byte DOSERR_FILE, 22, "File allocation error", 0
    .byte DOSERR_EOF, 12, "End of file", 0
    .byte DOSERR_ACCV, 22, "File access violation", 0
    .byte DOSERR_IPROC, 19, "Invalid process id", 0
    .byte DOSERR_NHAND, 22, "No spare file handles", 0
    .byte DOSERR_IHAND, 20, "Invalid file handle", 0
    .byte DOSERR_NOPEN, 21, "File handle not open", 0
    .byte DOSERR_IDEV, 25, "Invalid device operation", 0
    .byte DOSERR_IENV, 27, "Invalid environment string", 0
    .byte DOSERR_ELONG, 28, "Environment string too long", 0
    .byte DOSERR_IDATE, 13, "Invalid date", 0
    .byte DOSERR_ITIME, 13, "Invalid time", 0
    .byte DOSERR_RAMDX, 35, "RAM disk (drive H:) already exists", 0
    .byte DOSERR_NRAMD, 24, "RAM disk does not exist", 0
    .byte DOSERR_HDEAD, 29, "File handle has been deleted", 0
    .byte DOSERR_ISBFN, 28, "Invalid sub-function number", 0
    .byte DOSERR_IFCB, 27, "Invalid File Control Block", 0
    .byte DOSERR_STOP, 18, "Ctrl-STOP pressed", 0
    .byte DOSERR_CTRLC, 15, "Ctrl-C pressed", 0
    .byte DOSERR_ABORT, 23, "Disk operation aborted", 0
    .byte DOSERR_OUTERR, 25, "Error on standard output", 0
    .byte DOSERR_INERR, 24, "Error on standard input", 0
    .byte DOSERR_BADCOM, 25, "Wrong version of command", 0
    .byte DOSERR_BADCM, 21, "Unrecognized command", 0
    .byte DOSERR_BUFUL, 17, "Command too long", 0
    .byte DOSERR_IPARM, 18, "Invalid parameter", 0
    .byte DOSERR_INP, 20, "Too many parameters", 0
    .byte DOSERR_NOPAR, 18, "Missing parameter", 0
    .byte DOSERR_IOPT, 15, "Invalid option", 0
    .byte DOSERR_BADNO, 15, "Invalid number", 0
    .byte DOSERR_NOHELP, 24, "File for HELP not found", 0
    .byte DOSERR_BADVER, 25, "Wrong version of MSX-DOS", 0
    .byte DOSERR_NOCAT, 36, "Cannot concatenate destination file", 0
    .byte DOSERR_BADEST, 31, "Cannot create destination file", 0
    .byte DOSERR_COPY, 34, "File cannot be copied onto itself", 0
    .byte DOSERR_OVDEST, 43, "Cannot overwrite previous destination file", 0
    .byte $7F, 33, "Insert MSX-DOS2 disk in drive ", 7, ":", 0       ; 7 stands where the drive's letter would be
    .byte $7E, 30, "Press any key to continue... ", 0
    .byte 0

;; <Messages> in Japanese, in the code Shift JIS.
JapaneseMessages:
    .byte MESSAGE_NO_MEMORY, 19
    .byte $83, $81, $83, $82, $83, $8A, $82, $AA, $91, $AB, $82, $E8, $82, $DC, $82, $B9
    .byte $82, $F1, 0
    .byte MESSAGE_DRIVE, 16
    .byte $83, $68, $83, $89, $83, $43, $83, $75, $96, $BC, $82, $CD, $3F, $20, $28, 0
    .byte MESSAGE_DRIVES_END, 3
    .byte $29, $20, 0
    .byte MESSAGE_FORMAT_READY, 24
    .byte $89, $BD, $82, $A9, $83, $4C, $81, $5B, $82, $F0, $89, $9F, $82, $B5, $82, $C4
    .byte $89, $BA, $82, $B3, $82, $A2, $20, 0
    .byte MESSAGE_ABORTED, 17
    .byte $91, $C5, $82, $BF, $90, $D8, $82, $E7, $82, $EA, $82, $DC, $82, $B5, $82, $BD
    .byte 0
    .byte MESSAGE_FORMATTED, 27
    .byte $83, $74, $83, $48, $81, $5B, $83, $7D, $83, $62, $83, $67, $82, $AA, $8A, $AE
    .byte $97, $B9, $82, $B5, $82, $DC, $82, $B5, $82, $BD, 0
    .byte MESSAGE_INSERT_DISK, 9
    .byte $83, $68, $83, $89, $83, $43, $83, $75, 0
    .byte MESSAGE_DISK_END, 22
    .byte $3A, $97, $70, $82, $CC, $83, $66, $83, $42, $83, $58, $83, $4E, $82, $F0, $93
    .byte $FC, $82, $EA, $82, $C4, 0
    .byte MESSAGE_DISK_READY, 23
    .byte $89, $BD, $82, $A9, $83, $4C, $81, $5B, $82, $F0, $89, $9F, $82, $B5, $82, $C4
    .byte $89, $BA, $82, $B3, $82, $A2, 0
    .byte MESSAGE_ERROR, 5
    .byte $2A, $2A, $2A, $20, 0
    .byte MESSAGE_SYSTEM_ERROR, 16
    .byte $83, $56, $83, $58, $83, $65, $83, $80, $83, $47, $83, $89, $81, $5B, $20, 0
    .byte MESSAGE_USER_ERROR, 16
    .byte $83, $86, $81, $5B, $83, $55, $81, $5B, $83, $47, $83, $89, $81, $5B, $20, 0
    .byte 0

;; <ErrorTexts> in Japanese, in the code Shift JIS.
JapaneseErrorTexts:
    .byte DOSERR_NCOMP, 29
    .byte $82, $B1, $82, $CC, $83, $66, $83, $42, $83, $58, $83, $4E, $82, $CD, $8E, $67
    .byte $97, $70, $82, $C5, $82, $AB, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_WRERR, 17
    .byte $8F, $91, $82, $AB, $8D, $9E, $82, $DD, $88, $D9, $8F, $ED, $82, $C5, $82, $B7
    .byte 0
    .byte DOSERR_DISK, 19
    .byte $83, $66, $83, $42, $83, $58, $83, $4E, $82, $AA, $88, $D9, $8F, $ED, $82, $C5
    .byte $82, $B7, 0
    .byte DOSERR_NRDY, 25
    .byte $83, $66, $83, $42, $83, $58, $83, $4E, $82, $AA, $93, $FC, $82, $C1, $82, $C4
    .byte $82, $A2, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_VERFY, 29
    .byte $90, $B3, $82, $B5, $82, $AD, $8F, $91, $82, $AB, $8D, $9E, $82, $DC, $82, $EA
    .byte $82, $DC, $82, $B9, $82, $F1, $82, $C5, $82, $B5, $82, $BD, 0
    .byte DOSERR_DATA, 27
    .byte $83, $66, $83, $42, $83, $58, $83, $4E, $82, $CC, $83, $66, $81, $5B, $83, $5E
    .byte $82, $AA, $88, $D9, $8F, $ED, $82, $C5, $82, $B7, 0
    .byte DOSERR_RNF, 25
    .byte $83, $5A, $83, $4E, $83, $5E, $81, $5B, $82, $AA, $8C, $A9, $82, $C2, $82, $A9
    .byte $82, $E8, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_WPROT, 35
    .byte $83, $66, $83, $42, $83, $58, $83, $4E, $82, $AA, $8F, $91, $82, $AB, $8D, $9E
    .byte $82, $DD, $95, $DB, $8C, $EC, $82, $B3, $82, $EA, $82, $C4, $82, $A2, $82, $DC
    .byte $82, $B7, 0
    .byte DOSERR_UFORM, 37
    .byte $83, $66, $83, $42, $83, $58, $83, $4E, $82, $AA, $83, $74, $83, $48, $81, $5B
    .byte $83, $7D, $83, $62, $83, $67, $82, $B3, $82, $EA, $82, $C4, $82, $A2, $82, $DC
    .byte $82, $B9, $82, $F1, 0
    .byte DOSERR_NDOS, 30
    .byte $4D, $53, $58, $2D, $44, $4F, $53, $83, $66, $83, $42, $83, $58, $83, $4E, $82
    .byte $C5, $82, $CD, $82, $A0, $82, $E8, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_WDISK, 19
    .byte $83, $66, $83, $42, $83, $58, $83, $4E, $82, $AA, $88, $E1, $82, $A2, $82, $DC
    .byte $82, $B7, 0
    .byte DOSERR_WFILE, 39
    .byte $82, $B1, $82, $CC, $83, $74, $83, $40, $83, $43, $83, $8B, $97, $70, $82, $CC
    .byte $83, $66, $83, $42, $83, $58, $83, $4E, $82, $C5, $82, $CD, $82, $A0, $82, $E8
    .byte $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_SEEK, 17
    .byte $83, $56, $81, $5B, $83, $4E, $83, $47, $83, $89, $81, $5B, $82, $C5, $82, $B7
    .byte 0
    .byte DOSERR_IFAT, 12
    .byte $46, $41, $54, $88, $D9, $8F, $ED, $82, $C5, $82, $B7, 0
    .byte DOSERR_IFORM, 37
    .byte $82, $B1, $82, $CC, $83, $68, $83, $89, $83, $43, $83, $75, $82, $CD, $83, $74
    .byte $83, $48, $81, $5B, $83, $7D, $83, $62, $83, $67, $82, $C5, $82, $AB, $82, $DC
    .byte $82, $B9, $82, $F1, 0
    .byte DOSERR_INTER, 14
    .byte $44, $4F, $53, $82, $AA, $88, $D9, $8F, $ED, $82, $C5, $82, $B7, 0
    .byte DOSERR_NORAM, 17
    .byte $83, $81, $83, $82, $83, $8A, $81, $5B, $95, $73, $91, $AB, $82, $C5, $82, $B7
    .byte 0
    .byte DOSERR_IBDOS, 36
    .byte $96, $B3, $8C, $F8, $82, $C8, $4D, $53, $58, $2D, $44, $4F, $53, $83, $74, $83
    .byte $40, $83, $93, $83, $4E, $83, $56, $83, $87, $83, $93, $94, $D4, $8D, $86, $82
    .byte $C5, $82, $B7, 0
    .byte DOSERR_IDRV, 21
    .byte $96, $B3, $8C, $F8, $82, $C8, $83, $68, $83, $89, $83, $43, $83, $75, $96, $BC
    .byte $82, $C5, $82, $B7, 0
    .byte DOSERR_IFNM, 21
    .byte $95, $73, $90, $B3, $82, $C8, $83, $74, $83, $40, $83, $43, $83, $8B, $96, $BC
    .byte $82, $C5, $82, $B7, 0
    .byte DOSERR_IPATH, 17
    .byte $96, $B3, $8C, $F8, $82, $C8, $83, $70, $83, $58, $96, $BC, $82, $C5, $82, $B7
    .byte 0
    .byte DOSERR_PLONG, 19
    .byte $83, $70, $83, $58, $96, $BC, $82, $AA, $92, $B7, $89, $DF, $82, $AC, $82, $DC
    .byte $82, $B7, 0
    .byte DOSERR_NOFIL, 25
    .byte $83, $74, $83, $40, $83, $43, $83, $8B, $82, $AA, $8C, $A9, $82, $C2, $82, $A9
    .byte $82, $E8, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_NODIR, 29
    .byte $83, $66, $83, $42, $83, $8C, $83, $4E, $83, $67, $83, $8A, $82, $AA, $8C, $A9
    .byte $82, $C2, $82, $A9, $82, $E8, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_DRFUL, 33
    .byte $83, $8B, $81, $5B, $83, $67, $83, $66, $83, $42, $83, $8C, $83, $4E, $83, $67
    .byte $83, $8A, $82, $AA, $82, $A2, $82, $C1, $82, $CF, $82, $A2, $82, $C5, $82, $B7
    .byte 0
    .byte DOSERR_DKFUL, 23
    .byte $83, $66, $83, $42, $83, $58, $83, $4E, $82, $AA, $82, $A2, $82, $C1, $82, $CF
    .byte $82, $A2, $82, $C5, $82, $B7, 0
    .byte DOSERR_DUPF, 27
    .byte $83, $74, $83, $40, $83, $43, $83, $8B, $96, $BC, $82, $AA, $8F, $64, $95, $A1
    .byte $82, $B5, $82, $C4, $82, $A2, $82, $DC, $82, $B7, 0
    .byte DOSERR_DIRE, 29
    .byte $83, $66, $83, $42, $83, $8C, $83, $4E, $83, $67, $83, $8A, $82, $AA, $88, $DA
    .byte $93, $AE, $82, $C5, $82, $AB, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_FILRO, 27
    .byte $83, $74, $83, $40, $83, $43, $83, $8B, $82, $AA, $93, $C7, $82, $DD, $8F, $6F
    .byte $82, $B5, $90, $EA, $97, $70, $82, $C5, $82, $B7, 0
    .byte DOSERR_DIRNE, 31
    .byte $83, $66, $83, $42, $83, $8C, $83, $4E, $83, $67, $83, $8A, $82, $AA, $8B, $F3
    .byte $82, $C5, $82, $CD, $82, $A0, $82, $E8, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_IATTR, 15
    .byte $96, $B3, $8C, $F8, $82, $C8, $91, $AE, $90, $AB, $82, $C5, $82, $B7, 0
    .byte DOSERR_DOT, 30
    .byte $2E, $82, $E2, $2E, $2E, $82, $C9, $91, $CE, $82, $B5, $82, $C4, $82, $CD, $91
    .byte $80, $8D, $EC, $82, $C5, $82, $AB, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_SYSX, 31
    .byte $83, $56, $83, $58, $83, $65, $83, $80, $83, $74, $83, $40, $83, $43, $83, $8B
    .byte $82, $AA, $8A, $F9, $82, $C9, $82, $A0, $82, $E8, $82, $DC, $82, $B7, 0
    .byte DOSERR_DIRX, 27
    .byte $83, $66, $83, $42, $83, $8C, $83, $4E, $83, $67, $83, $8A, $82, $AA, $8A, $F9
    .byte $82, $C9, $82, $A0, $82, $E8, $82, $DC, $82, $B7, 0
    .byte DOSERR_FILEX, 23
    .byte $83, $74, $83, $40, $83, $43, $83, $8B, $82, $AA, $8A, $F9, $82, $C9, $82, $A0
    .byte $82, $E8, $82, $DC, $82, $B7, 0
    .byte DOSERR_FOPEN, 21
    .byte $83, $74, $83, $40, $83, $43, $83, $8B, $82, $AA, $8E, $67, $97, $70, $92, $86
    .byte $82, $C5, $82, $B7, 0
    .byte DOSERR_OV64K, 28
    .byte $36, $34, $4B, $82, $F0, $89, $7A, $82, $A6, $82, $E9, $93, $5D, $91, $97, $82
    .byte $CD, $82, $C5, $82, $AB, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_FILE, 23
    .byte $83, $74, $83, $40, $83, $43, $83, $8B, $82, $CC, $8A, $84, $93, $96, $88, $D9
    .byte $8F, $ED, $82, $C5, $82, $B7, 0
    .byte DOSERR_EOF, 21
    .byte $83, $74, $83, $40, $83, $43, $83, $8B, $82, $CC, $8F, $49, $82, $ED, $82, $E8
    .byte $82, $C5, $82, $B7, 0
    .byte DOSERR_ACCV, 25
    .byte $83, $74, $83, $40, $83, $43, $83, $8B, $83, $41, $83, $4E, $83, $5A, $83, $58
    .byte $88, $D9, $8F, $ED, $82, $C5, $82, $B7, 0
    .byte DOSERR_IPROC, 21
    .byte $96, $B3, $8C, $F8, $82, $C8, $83, $76, $83, $8D, $83, $5A, $83, $58, $49, $44
    .byte $82, $C5, $82, $B7, 0
    .byte DOSERR_NHAND, 29
    .byte $83, $74, $83, $40, $83, $43, $83, $8B, $83, $6E, $83, $93, $83, $68, $83, $8B
    .byte $82, $AA, $91, $AB, $82, $E8, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_IHAND, 27
    .byte $96, $B3, $8C, $F8, $82, $C8, $83, $74, $83, $40, $83, $43, $83, $8B, $83, $6E
    .byte $83, $93, $83, $68, $83, $8B, $82, $C5, $82, $B7, 0
    .byte DOSERR_NOPEN, 41
    .byte $83, $74, $83, $40, $83, $43, $83, $8B, $83, $6E, $83, $93, $83, $68, $83, $8B
    .byte $82, $AA, $83, $49, $81, $5B, $83, $76, $83, $93, $82, $B3, $82, $EA, $82, $C4
    .byte $82, $A2, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_IDEV, 33
    .byte $96, $B3, $8C, $F8, $82, $C8, $83, $66, $83, $6F, $83, $43, $83, $58, $83, $49
    .byte $83, $79, $83, $8C, $81, $5B, $83, $56, $83, $87, $83, $93, $82, $C5, $82, $B7
    .byte 0
    .byte DOSERR_IENV, 19
    .byte $96, $B3, $8C, $F8, $82, $C8, $8A, $C2, $8B, $AB, $95, $CF, $90, $94, $82, $C5
    .byte $82, $B7, 0
    .byte DOSERR_ELONG, 21
    .byte $8A, $C2, $8B, $AB, $95, $CF, $90, $94, $82, $AA, $92, $B7, $89, $DF, $82, $AC
    .byte $82, $DC, $82, $B7, 0
    .byte DOSERR_IDATE, 17
    .byte $96, $B3, $8C, $F8, $82, $C8, $93, $FA, $95, $74, $82, $AF, $82, $C5, $82, $B7
    .byte 0
    .byte DOSERR_ITIME, 15
    .byte $96, $B3, $8C, $F8, $82, $C8, $8E, $9E, $8A, $D4, $82, $C5, $82, $B7, 0
    .byte DOSERR_RAMDX, 35
    .byte $52, $41, $4D, $20, $44, $49, $53, $4B, $28, $83, $68, $83, $89, $83, $43, $83
    .byte $75, $48, $3A, $29, $82, $CD, $8A, $F9, $82, $C9, $82, $A0, $82, $E8, $82, $DC
    .byte $82, $B7, 0
    .byte DOSERR_NRAMD, 21
    .byte $52, $41, $4D, $20, $44, $49, $53, $4B, $82, $AA, $82, $A0, $82, $E8, $82, $DC
    .byte $82, $B9, $82, $F1, 0
    .byte DOSERR_HDEAD, 27
    .byte $83, $74, $83, $40, $83, $43, $83, $8B, $82, $AA, $8F, $C1, $8B, $8E, $82, $B3
    .byte $82, $EA, $82, $C4, $82, $A2, $82, $DC, $82, $B7, 0
    .byte DOSERR_ISBFN, 33
    .byte $96, $B3, $8C, $F8, $82, $C8, $83, $54, $83, $75, $83, $74, $83, $40, $83, $93
    .byte $83, $4E, $83, $56, $83, $87, $83, $93, $94, $D4, $8D, $86, $82, $C5, $82, $B7
    .byte 0
    .byte DOSERR_IFCB, 14
    .byte $96, $B3, $8C, $F8, $82, $C8, $46, $43, $42, $82, $C5, $82, $B7, 0
    .byte DOSERR_STOP, 24
    .byte $43, $74, $72, $6C, $2D, $53, $54, $4F, $50, $82, $AA, $89, $9F, $82, $B3, $82
    .byte $EA, $82, $DC, $82, $B5, $82, $BD, 0
    .byte DOSERR_CTRLC, 21
    .byte $43, $74, $72, $6C, $2D, $43, $82, $AA, $89, $9F, $82, $B3, $82, $EA, $82, $DC
    .byte $82, $B5, $82, $BD, 0
    .byte DOSERR_ABORT, 33
    .byte $83, $66, $83, $42, $83, $58, $83, $4E, $93, $FC, $8F, $6F, $97, $CD, $82, $AA
    .byte $91, $C5, $82, $BF, $90, $D8, $82, $E7, $82, $EA, $82, $DC, $82, $B5, $82, $BD
    .byte 0
    .byte DOSERR_OUTERR, 29
    .byte $95, $57, $8F, $80, $8F, $6F, $97, $CD, $82, $C5, $83, $47, $83, $89, $81, $5B
    .byte $82, $AA, $8B, $4E, $82, $AB, $82, $DC, $82, $B5, $82, $BD, 0
    .byte DOSERR_INERR, 29
    .byte $95, $57, $8F, $80, $93, $FC, $97, $CD, $82, $C5, $83, $47, $83, $89, $81, $5B
    .byte $82, $AA, $8B, $4E, $82, $AB, $82, $DC, $82, $B5, $82, $BD, 0
    .byte DOSERR_BADCOM, 31
    .byte $83, $52, $83, $7D, $83, $93, $83, $68, $82, $CC, $83, $6F, $81, $5B, $83, $57
    .byte $83, $87, $83, $93, $82, $AA, $88, $E1, $82, $A2, $82, $DC, $82, $B7, 0
    .byte DOSERR_BADCM, 19
    .byte $83, $52, $83, $7D, $83, $93, $83, $68, $82, $AA, $88, $E1, $82, $A2, $82, $DC
    .byte $82, $B7, 0
    .byte DOSERR_BUFUL, 21
    .byte $83, $52, $83, $7D, $83, $93, $83, $68, $82, $AA, $92, $B7, $82, $B7, $82, $AC
    .byte $82, $DC, $82, $B7, 0
    .byte DOSERR_IPARM, 21
    .byte $96, $B3, $8C, $F8, $82, $C8, $83, $70, $83, $89, $83, $81, $81, $5B, $83, $5E
    .byte $82, $C5, $82, $B7, 0
    .byte DOSERR_INP, 23
    .byte $83, $70, $83, $89, $83, $81, $81, $5B, $83, $5E, $82, $AA, $91, $BD, $82, $B7
    .byte $82, $AC, $82, $DC, $82, $B7, 0
    .byte DOSERR_NOPAR, 27
    .byte $83, $70, $83, $89, $83, $81, $81, $5B, $83, $5E, $82, $AA, $95, $73, $91, $AB
    .byte $82, $B5, $82, $C4, $82, $A2, $82, $DC, $82, $B7, 0
    .byte DOSERR_IOPT, 25
    .byte $96, $B3, $8C, $F8, $82, $C8, $83, $49, $83, $76, $83, $56, $83, $87, $83, $93
    .byte $8E, $77, $92, $E8, $82, $C5, $82, $B7, 0
    .byte DOSERR_BADNO, 15
    .byte $96, $B3, $8C, $F8, $82, $C8, $90, $94, $92, $6C, $82, $C5, $82, $B7, 0
    .byte DOSERR_NOHELP, 29
    .byte $48, $45, $4C, $50, $83, $74, $83, $40, $83, $43, $83, $8B, $82, $AA, $8C, $A9
    .byte $82, $C2, $82, $A9, $82, $E8, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_BADVER, 30
    .byte $4D, $53, $58, $2D, $44, $4F, $53, $82, $CC, $83, $6F, $81, $5B, $83, $57, $83
    .byte $87, $83, $93, $82, $AA, $88, $E1, $82, $A2, $82, $DC, $82, $B7, 0
    .byte DOSERR_NOCAT, 31
    .byte $95, $A1, $8E, $CA, $90, $E6, $83, $74, $83, $40, $83, $43, $83, $8B, $82, $CD
    .byte $8C, $8B, $8D, $87, $82, $C5, $82, $AB, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_BADEST, 25
    .byte $83, $74, $83, $40, $83, $43, $83, $8B, $82, $F0, $8D, $EC, $90, $AC, $82, $C5
    .byte $82, $AB, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_COPY, 29
    .byte $8E, $A9, $95, $AA, $8E, $A9, $90, $67, $82, $C9, $82, $CD, $83, $52, $83, $73
    .byte $81, $5B, $82, $C5, $82, $AB, $82, $DC, $82, $B9, $82, $F1, 0
    .byte DOSERR_OVDEST, 31
    .byte $83, $74, $83, $40, $83, $43, $83, $8B, $82, $CC, $8F, $64, $82, $CB, $8F, $91
    .byte $82, $AB, $82, $AA, $82, $C5, $82, $AB, $82, $DC, $82, $B9, $82, $F1, 0
    .byte $7F, 42
    .byte $4D, $53, $58, $2D, $44, $4F, $53, $32, $20, $82, $CC, $83, $66, $83, $42, $83
    .byte $58, $83, $4E, $82, $F0, $83, $68, $83, $89, $83, $43, $83, $75, $20, $07, $3A
    .byte $20, $82, $C9, $93, $FC, $82, $EA, $82, $C4, 0
    .byte $7E, 24
    .byte $89, $BD, $82, $A9, $83, $4C, $81, $5B, $82, $F0, $89, $9F, $82, $B5, $82, $C4
    .byte $89, $BA, $82, $B3, $82, $A2, $20, 0
    .byte 0
