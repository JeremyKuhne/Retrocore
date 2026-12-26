; COMMODORE 1581 DOS: THE PARSER, THE COMMANDS AND THE CHANNELS ($8000-$8E0C)

; The checksums, the command parser, the name parser, the directory search, the commands for disks, files, blocks and
; memory, and the first of the channels' routines. Much of it is the 1541's code, as in Dos1541.Commands.asm.

;; The ROM's signature, low byte: the CRC that SIGNATURE computes over everything after these two bytes. 318045-02
;; still has the value of 318045-01, which no longer matches, so U0>T fails there.
SIGNATURE_LO:
    .byte $4D

;; The ROM's signature, high byte.
SIGNATURE_HI:
    .byte $19

;; A byte that makes the start-up checksum of the ROM (RM10) come out right.
CCHKSM:
    .byte $CD

;; A version byte, 1. Nothing in the ROM reads it.
DVERSION:
    .byte $01

;; Runs the command in CMDBUF. It clears WBAM and sets the error message to 00, OK. A string that arrived as an OPEN
;; on a data channel (bit 7 of ORGSA set, channel not 15) is a file name and goes to OPEN. Any other is a command: its
;; first letter is looked up in CMDTBL, the names of the R, S and N commands (index PCMD and up) are parsed first by
;; TAGCMD, and the handler is reached through CJUMPL and CJUMPH, which point at the jumps at $FF00. Errors: 31 =
;; SYNTAX ERROR, the letter is not a command's.
PARSXQ:
    LDA #0
    STA WBAM
    JSR OKERR
    LDA ORGSA
    BPL PS05
    AND #$F
    CMP #$F
    BEQ PS05
    JMP OPEN

;; A command: CMDSET prepares the tables and the length, and the first letter goes to CHAR.
PS05:
    JSR CMDSET
    LDA (CB),Y
    STA CHAR
    LDX #NCMDS-1

;; Looks for the letter in CMDTBL, from the last entry.
PS10:
    LDA CMDTBL,X
    CMP CHAR
    BEQ PS20
    DEX
    BPL PS10

;; 31 SYNTAX ERROR, for a letter that is no command. Drive number 1 and an impossible directory line come here too.
BCERR:
    LDA #BADCMD
    JMP CMDERR

;; Found: CMDNUM = the command's index. From PCMD on the names are parsed first.
PS20:
    STX CMDNUM
    CPX #PCMD
    BCC PS30
    JSR TAGCMD

;; Jumps to the handler's address from CJUMPL and CJUMPH, through TEMP.
PS30:
    LDX CMDNUM
    LDA CJUMPL,X
    STA TEMP
    LDA CJUMPH,X
    STA TEMP+1
    JMP (TEMP)

;; Ends a command successfully. It clears WBAM, then ends as ENDSAV does. On entry: ENDSAV is where the OPEN of a file
;; ends, with WBAM left as it is; SCREND is where the scratch command ends, with its count in TRACK; SCREN1 is where
;; CLOSE ends when an error is held, so that its message stays. Errors: CMDERR runs instead when ERWORD holds an
;; error.
ENDCMD:
    LDA #0
    STA WBAM

;; The OPEN of a file, but for append, B-A and B-F end here, like ENDCMD but with WBAM left as it is. If ERWORD holds
;; an error, CMDERR ends the command; otherwise the message is 00, OK, with track 0 and sector 0.
ENDSAV:
    LDA ERWORD
    BEQ ENDSAV_OK
    JMP CMDERR
ENDSAV_OK:
    LDY #0
    TYA
    STA TRACK

;; The scratch command ends here: message 1 (FILES SCRATCHED) with TRACK as the count and Y as the sector.
;; In: A = the message number, Y = the sector (0), TRACK = the count
SCREND:
    STY SECTOR

;; The partition command ends here, with TRACK and SECTOR set: sets the message A and stops the error LED.
;; In: A = the message number, Y = 0
PARTEND:
    STY CB
    JSR ERRMSG
    JSR ERROFF

;; CLOSE ends here when an error is held (ERWORD), so that its message stays: NODRV is cleared, CMDBUF is cleared and
;; both internal channels are freed.
SCREN1:
    LDA #0
    STA NODRV
    JSR CLRCB
    JMP FREICH

;; Zeroes the CMDLEN bytes of CMDBUF. X is preserved.
;; Out: CMDBUF = 0 throughout
CLRCB:
    LDY #CMDLEN-1
    LDA #0

;; Each byte of CMDBUF, from the last.
CLRB2:
    STA CMDBUF,Y
    DEY
    BPL CLRB2
    RTS

;; Ends a command with error A: track and sector 0 in the message, then CMDER2, which sets the error channel and does
;; not return.
;; In: A = the error number
CMDERR:
    LDY #0
    STY TRACK
    STY SECTOR
    JMP CMDER2

;; Finds the drive of a string that names at most a drive (I, V, OPEN of "$"). FILTBL is the place before the ':', or
;; 0 when there is none; then SETANY looks for the drive number.
;; Out: IMAGE = $FF when none was given
SIMPRS:
    LDX #0
    STX FILTBL
    LDA #':'
    JSR PARSE
    BEQ SP10
    DEY
    DEY
    STY FILTBL

;; Jumps to SETANY.
SP10:
    JMP SETANY

;; Scans the string from its start for ':' (through PARSE).
;; Out: Y = the place just past it, or 0 with zero set when there is none; X = the commas before it
PRSCLN:
    LDY #0
    LDX #0
    LDA #':'
    JMP PARSE

;; Works out the names of a string with ':' and perhaps '=': each name's start in FILTBL, the counts in F1CNT and
;; F2CNT, F2PTR, and IMAGE, the string's shape. IMAGE's bit 7 means a pattern in the first names, bit 6 more than one
;; first name, bit 5 first names given; bits 3, 2 and 1 are the same for the second names, and bit 0 means no second
;; names. A bit that the command's byte of STRUCT forbids is a syntax error. On entry: TC30 is entered with Y past the
;; ':' and X its commas, as PRSCLN leaves them (DSKCPY does this); TC35 is entered with FILTBL set (the directory load
;; does this). Errors: 30 = SYNTAX ERROR, the shape is forbidden for the command; 34 = SYNTAX ERROR, no ':' or a ','
;; before it.
TAGCMD:
    JSR PRSCLN
    BNE TC30

;; No ':', or a ',' before it: 34 SYNTAX ERROR, no file given.
TC25:
    LDA #NOFILE
    JMP CMDERR

;; With Y past the ':' and X its commas, as PRSCLN leaves them: FILTBL = the place before the ':', where the drive is.
TC30:
    DEY
    DEY
    STY FILTBL
    TXA
    BNE TC25

;; With FILTBL set: scans on for '='.
TC35:
    LDA #'='
    JSR PARSE
    TXA
    BEQ TC40
    LDA #%01000000

;; Sets IMAGE's bit 5 and bit 0, and bit 6 too if there is more than one name. F1CNT and F2CNT are the names' count,
;; so no second names yet. Bit 7 is set if any had a pattern, and PATFLG is cleared.
TC40:
    ORA #%00100001
    STA IMAGE
    INX
    STX F1CNT
    STX F2CNT
    LDA PATFLG
    BEQ TC50
    LDA #%10000000
    ORA IMAGE
    STA IMAGE
    LDA #0
    STA PATFLG

;; Y = 0 means no '='. Otherwise the second names' start goes into FILTBL, F2PTR = F1CNT, and the rest of the string
;; is scanned (for a shifted RETURN, which a command line does not hold); F2CNT = the names in all.
TC50:
    TYA
    BEQ TC75
    STA FILTBL,X
    LDA F1CNT
    STA F2PTR
    LDA #$8D
    JSR PARSE
    INX
    STX F2CNT
    DEX
    LDA PATFLG
    BEQ TC60
    LDA #%1000

;; Bit 2 if there is more than one second name.
TC60:
    CPX F1CNT
    BEQ TC70
    ORA #%0100

;; Bit 1 set and bit 0 cleared (one EOR does both), with bits 3 and 2.
TC70:
    ORA #%0011
    EOR IMAGE
    STA IMAGE

;; IMAGE against the command's byte of STRUCT: a bit in both is a syntax error. Otherwise returns.
TC75:
    LDA IMAGE
    LDX CMDNUM
    AND STRUCT,X
    BNE TC80
    RTS

;; 30 SYNTAX ERROR.
TC80:
    STA ERWORD
    LDA #BADSYN
    JMP CMDERR

; Scans CMDBUF from Y to CMDSIZ for the character A. On the way it puts the start of each name after a ',' into
; FILTBL+1,X and marks in PATTYP the names with '*' or '?' (PATFLG counts them). Each ',' passed adds 1 to X; when X
; reaches MXFILS-1 the scan stops as if the character were not there. FILTBL+1,X = CMDSIZ, the end of the last name.
; In: A = the character to find, X = the index of the name being scanned, Y = where to start
; Out: Y = the place just past the character, or 0 with zero set when it was not found; X = X in plus the commas
; passed
PARSE:
    STA CHAR

;; The next character; the string's end is the not-found case.
PR10:
    CPY CMDSIZ
    BCS PR30
    LDA (CB),Y
    INY
    CMP CHAR
    BEQ PR35
    CMP #'*'
    BEQ PR20
    CMP #'?'
    BNE PR25

;; '*' or '?': PATFLG counts it.
PR20:
    INC PATFLG

;; A ',' ends a name: the next one's start goes into FILTBL+1,X.
PR25:
    CMP #','
    BNE PR10
    TYA
    STA FILTBL+1,X
    LDA PATFLG
    AND #$7F
    BEQ PR28
    LDA #$80
    STA PATTYP,X
    STA PATFLG

;; X on; at MXFILS-1 names the scan stops as not found.
PR28:
    INX
    CPX #MXFILS-1
    BCC PR10

;; Not found: Y = 0.
PR30:
    LDY #0

;; The last name's end, CMDSIZ, goes into FILTBL+1,X, with its pattern mark.
PR35:
    LDA CMDSIZ
    STA FILTBL+1,X
    LDA PATFLG
    AND #$7F
    BEQ PR40
    LDA #$80
    STA PATTYP,X

;; A = Y, with zero set if it is 0.
PR40:
    TYA
    RTS

;; Sets CMDSIZ from the command buffer's count (CBPTR in BUFTAB), without a RETURN at the end (or one before the last
;; character). A command that starts with "U0" is a burst command, whose data may hold a $0D byte, so its end is never
;; taken for a RETURN. More than CMDLEN characters is a 32 SYNTAX ERROR, line too long, with CMDNUM = $FF. Then goes
;; on into CMDRST.
CMDSET:
    LDY BUFTAB+CBPTR
    BEQ CS08
    DEY
    BEQ CS07
    LDA CMDBUF
    CMP #'U'
    BNE CMDSET_LAST_CHAR
    LDA CMDBUF+1
    CMP #'0'
    BEQ CMDSET_LAST_BURST
CMDSET_LAST_CHAR:
    LDA CMDBUF,Y
    .byte SKIP2
CMDSET_LAST_BURST:
    LDA #0
    CMP #CR
    BEQ CS08
    DEY
    LDA CMDBUF
    CMP #'U'
    BNE CMDSET_PREVIOUS_CHAR
    LDA CMDBUF+1
    CMP #'0'
    BEQ CMDSET_PREVIOUS_BURST
CMDSET_PREVIOUS_CHAR:
    LDA CMDBUF,Y
    .byte SKIP2
CMDSET_PREVIOUS_BURST:
    LDA #0
    CMP #CR
    BEQ CS08
    INY

;; No RETURN: the whole count.
CS07:
    INY

;; CMDSIZ = Y, and the length is checked.
CS08:
    STY CMDSIZ
    CPY #CMDLEN+1
    LDY #$FF
    BCC CMDRST
    STY CMDNUM
    LDA #LONGLN
    JMP CMDERR

;; Clears the buffer's count, REC, TYPE, TYPFLG, F1PTR, F2PTR, F1CNT, F2CNT, PATFLG and ERWORD, and the MXFILS entries
;; of each file name table (FILTBL, ENTSEC, ENTIND, FILDRV, PATTYP, FILTRK and FILSEC). The directory load enters here
;; to search by name alone.
CMDRST:
    LDY #0
    TYA
    STA BUFTAB+CBPTR
    STA REC
    STA TYPE
    STA TYPFLG
    STA F1PTR
    STA F2PTR
    STA F1CNT
    STA F2CNT
    STA PATFLG
    STA ERWORD
    LDX #MXFILS

;; Each table's entry X-1, from the last.
CS10:
    STA FILTBL-1,X
    STA ENTSEC-1,X
    STA ENTIND-1,X
    STA FILDRV-1,X
    STA PATTYP-1,X
    STA FILTRK-1,X
    STA FILSEC-1,X
    DEX
    BNE CS10
    RTS

;; Stops the error LED's flashing: clears ERWORD and LEDPRINT's PWR_LED bit.
;; Out: ERWORD = 0
ERROFF:
    LDA #0
    STA ERWORD
    LDA LEDPRINT
    AND #ALL-PWR_LED
    STA LEDPRINT
    RTS

;; Starts the error LED flashing, by setting ERWORD to 80, and falls into SETLDS.
;; Out: ERWORD = 80
ERRON:
    LDA #80
    STA ERWORD

;; Lights the activity LED: sets its bit in LEDPRINT.
SETLDS:
    LDA LEDPRINT
    ORA #ACT_LED
    STA LEDPRINT
    RTS

;; Takes only the first name: F1CNT = F2CNT, and F2CNT and F2PTR = 1. Falls into ALLDRS.
ONEDRV:
    LDA F2CNT
    STA F1CNT
    LDA #1
    STA F2CNT
    STA F2PTR

;; Sets each name's drive, for names 0 to F2CNT-1: SETDRV's drive goes into FILDRV, with bit 7 set if it was not
;; given, and FILTBL is moved past its ':'.
ALLDRS:
    LDX #0

;; Each name, F1PTR keeping the index.
AD10:
    STX F1PTR
    LDA FILTBL,X
    JSR SETDRV
    LDX F1PTR
    STA FILTBL,X
    TYA
    STA FILDRV,X
    INX
    CPX F2CNT
    BCC AD10
    RTS

;; Finds the drive in a name. A "0:" there is drive 0; a name with no ':' gives drive 0 with bit 7 set, defaulted.
;; "1:" is an error, as there is no drive 1.
;; In: A = the place of a name in CMDBUF
;; Out: Y = the drive, A = the place past the ':' when there is one, else the place as it came in
SETDRV:
    TAX
    LDY #0
    LDA #':'
    CMP CMDBUF+1,X
    BEQ SD40
    CMP CMDBUF,X
    BNE SD50
    INX

;; Drive 0, not marked as defaulted: also for a character that is no drive number.
SD20:
    TYA

;; Bit 0 is the drive: '0' gives 0.
SD22:
    AND #1

;; Y = the drive, A = the place.
SD24:
    TAY
    TXA
    RTS

;; A ':' after the first character: '0' before it is the drive, '1' is 31 SYNTAX ERROR.
SD40:
    LDA CMDBUF,X
    INX
    INX
    CMP #'0'
    BEQ SD22
    CMP #'1'
    BNE SD20
    JMP BCERR

;; No ':' at the place SETDRV looks: the drive is the default in Y with bit 7 set, to say it was not given.
SD50:
    TYA
    ORA #$80
    AND #$81
    BNE SD24

;; Looks for a drive number in a command with at most a drive: the character at FILTBL or else the string's last
;; character, '0' or '1'. With neither, IMAGE = $FF. The number itself is not kept, as there is one drive. Then lights
;; the LED (SETLDS), which returns to the caller.
SETANY:
    LDA #0
    STA IMAGE
    LDY FILTBL

;; Tests the character at Y; the next try is the last character.
SA05:
    LDA (CB),Y
    JSR TST0V1
    BPL SA20
    INY
    CPY CMDSIZ
    BCS SA10
    LDY CMDSIZ
    DEY
    BNE SA05

;; No drive given: IMAGE = $FF.
SA10:
    DEC IMAGE

;; On to SETLDS.
SA20:
    JMP SETLDS

;; Takes the file type off the names. With second names, the last is taken off (F2CNT down one) as a file type: its
;; first letter is looked up in TYPLST and TYPFLG = the type's number. Without second names, or for a letter not
;; there, TYPFLG = 0 (S0:name=P scratches only programs).
;; Out: TYPFLG = the type, or 0
FS1SET:
    LDY #0
    LDA F1CNT
    CMP F2CNT
    BEQ FS15
    DEC F2CNT
    LDY F2CNT
    LDA FILTBL,Y
    TAY
    LDA (CB),Y
    LDY #NTYPES-1

;; Each type letter but the first (D), from the last.
FS10:
    CMP TYPLST,Y
    BEQ FS15
    DEY
    BNE FS10

;; TYPFLG = Y.
FS15:
    TYA
    STA TYPFLG
    RTS

;; Tells whether a character is '0' or '1'.
;; In: A = a character
;; Out: A = 0 or 1 for '0' or '1' with negative clear; any other character comes back with bit 7 set and negative set
TST0V1:
    CMP #'0'
    BEQ T0V1
    CMP #'1'
    BEQ T0V1
    ORA #$80

;; Keeps bits 7 and 0.
T0V1:
    AND #$81
    RTS

;; Gets the drive ready to be searched for the stream's names: DRVCNT and DRVFLG are 0, one drive, and a new disk is
;; initialized (AUTOI). Ends by turning on the LED. Errors: 74 = DRIVE NOT READY, there is no usable disk.
OPTSCH:
    LDA #0
    STA TEMP
    STA DRVFLG
    STA DRVCNT
    JSR AUTOI
    BEQ OS70
    LDA #NODRIV
    JSR CMDERR

;; On to SETLDS, which returns to the caller.
OS70:
    JMP SETLDS

; Looks up every name of the stream on the drives OPTSCH picks, filling the tables (FILTRK, FILSEC, PATTYP, ENTSEC,
; ENTIND) for each found. FOUND is nonzero once all are.
; Out: FOUND = nonzero when every name was found
LOOKUP:
    JSR OPTSCH

;; A search from the drive's first directory block (DELIND = 0: entries in use only).
LK05:
    LDA #0
    STA DELIND
    JSR SRCHST
    BNE LK25

;; The directory is used up. DRVCNT is 0, so there is no other drive to go on to.
LK10:
    DEC DRVCNT
    BPL LK05
    RTS

;; The next entry in use; zero set at the directory's end.
LK20:
    JSR SEARCH
    BEQ LK30

;; The entry against the names not yet found.
LK25:
    JSR COMPAR
    LDA FOUND
    BEQ LK26
    RTS

;; When no name matched (ENTFND negative) the next entry follows; otherwise the same entry again, for the other names.
LK26:
    LDA ENTFND
    BMI LK20
    BPL LK25

;; The end of the directory: if not all are found, on to LK10, which ends the search, as there is no other drive.
LK30:
    LDA FOUND
    BEQ LK10
    RTS

;; Finds the next entry that matches any name of the stream, after the one last found, whose sector (DIRSEC) is read
;; again; its details go into the tables. The three find routines share one body. On entry: FFST finds the first
;; matching entry, from the start of the directory (the scratch command enters here); FNDFIL goes on with the search
;; without reading the sector again.
;; Out: ENTFND = the matching name's index, or negative for none
FFRE:
    JSR SRRE
    BEQ FF10
    BNE FF25

;; Finds the first matching entry, from the start of the directory.
FFST:
    LDA #0
    STA DELIND
    JSR SRCHST
    BNE FF25
    STA FOUND

;; Done if FOUND says so; otherwise the search ends, as DRVCNT is 0.
FF10:
    LDA FOUND
    BNE FF40
    DEC DRVCNT
    BPL FFST
    RTS

;; Finds the next matching entry, going on with the search without reading the sector again.
FNDFIL:
    JSR SEARCH
    BEQ FF10

;; The entry against the names; no match, and not all found: the next entry.
FF25:
    JSR COMPAR
    LDX ENTFND
    BPL FF30
    LDA FOUND
    BEQ FNDFIL
    BNE FF40

;; A match: with TYPFLG set, its type must be that one, or the search goes on.
FF30:
    LDA TYPFLG
    BEQ FF40
    LDA PATTYP,X
    AND #TYPMSK
    CMP TYPFLG
    BNE FNDFIL

;; Returns.
FF40:
    RTS

;; Compares the entry at DIRBUF with each name of the stream not yet found, on its drive, with '?' and '*' as
;; patterns. On a match ENTFND = the name's index, and the name's tables get the entry's type, track, sector, place
;; and record size. Calls CMPCHK first, and falls into it at its end.
;; Out: ENTFND = the matching name's index, or $FF for none
COMPAR:
    LDX #$FF
    STX ENTFND
    INX
    STX PATFLG
    JSR CMPCHK
    BEQ CP10

;; Every name found, or no name left to compare with this entry: returns.
CP02:
    RTS

;; The next name not yet found.
CP05:
    JSR CC10
    BNE CP02

;; The name's drive must be this one. The rest of the test, for a default drive while two are searched, never matters
;; here.
CP10:
    LDA #0
    EOR FILDRV,X
    LSR
    BCC CP20
    AND #$40
    BEQ CP05
    LDA #2
    CMP DRVCNT
    BEQ CP05

;; From the name's start (FILTBL, LIMIT for its end) and the entry's byte 3.
CP20:
    LDA FILTBL,X
    TAX
    JSR FNDLMT
    LDY #3
    JMP CP33

;; A character that differs fails, unless it is '?' and the entry's name has not ended (shifted space).
CP30:
    LDA CMDBUF,X
    CMP (DIRBUF),Y
    BEQ CP32
    CMP #'?'
    BNE CP05
    LDA (DIRBUF),Y
    CMP #$A0
    BEQ CP05

;; Both indexes on.
CP32:
    INX
    INY

;; At the pattern's end (LIMIT), or a '*', which CP99 deals with.
CP33:
    CPX LIMIT
    BCS CP34
    LDA CMDBUF,X
    CMP #'*'
    BNE CP30
    JMP CP99

;; The pattern ended: the entry's name must end there too (16 characters or a shifted space).
CP34:
    CPY #19
    BCS CP40
    LDA (DIRBUF),Y
    CMP #$A0
    BNE CP05

;; A match: ENTFND, PATFLG, ENTIND and ENTSEC for it.
CP40:
    LDX F2PTR
    STX ENTFND
    LDA PATTYP,X
    AND #$80
    STA PATFLG
    LDA INDEX
    STA ENTIND,X
    LDA SECTOR
    STA ENTSEC,X
    LDY #0
    LDA (DIRBUF),Y
    INY
    PHA
    AND #$40
    STA TEMP
    PLA
    AND #$FF-$20
    BMI CP42
    ORA #$20

;; PATTYP = the entry's type with its locked bit, bit 5 set for a file not closed, and the name's pattern bit kept;
;; then the drive, the first track and sector, and the record size if REC has none.
CP42:
    AND #$27
    ORA TEMP
    STA TEMP
    LDA #$80
    AND PATTYP,X
    ORA TEMP
    STA PATTYP,X
    LDA FILDRV,X
    AND #$80
    STA FILDRV,X
    LDA (DIRBUF),Y
    STA FILTRK,X
    INY
    LDA (DIRBUF),Y
    STA FILSEC,X
    LDA REC
    BNE CMPCHK
    LDY #21
    LDA (DIRBUF),Y
    STA REC

;; Sets FOUND to 0 if some name of the stream is still unfound, else leaves it $FF. Starts from the last name; CC10
;; goes on from the one before F2PTR. COMPAR calls it first and falls into it at its end.
;; Out: FOUND = 0 if a name is unfound, else $FF
CMPCHK:
    LDA #$FF
    STA FOUND
    LDA F2CNT
    STA F2PTR

;; From the name before F2PTR.
CC10:
    DEC F2PTR
    BPL CC15
    RTS

;; A pattern always counts as not found; a name with a track is found.
CC15:
    LDX F2PTR
    LDA PATTYP,X
    BMI CC20
    LDA FILTRK,X
    BNE CC10

;; Not found: FOUND = 0.
CC20:
    LDA #0
    STA FOUND
    RTS

;; A '*' in the pattern. As the last character it matches the rest of the name. Otherwise the characters after it must
;; match the end of the entry's name, which the older drives ignore: both are compared backwards, '?' matching any
;; character, until the '*' is reached.
;; In: X = the '*' in CMDBUF
CP99:
    STX TMP+3
    LDX LIMIT
    DEX
    CPX TMP+3
    BEQ CP99_MATCH
    LDY #19
CP99_NAME_END:
    DEY
    LDA (DIRBUF),Y
    CMP #$A0
    BEQ CP99_NAME_END
CP99_COMPARE:
    LDA CMDBUF,X
    CMP (DIRBUF),Y
    BEQ CP99_NEXT
    CMP #'?'
    BNE CP99_NO_MATCH
CP99_NEXT:
    DEY
    DEX
    CPX TMP+3
    BNE CP99_COMPARE
CP99_MATCH:
    JMP CP40
CP99_NO_MATCH:
    JMP CP05

;; Starts a search at the directory's first block (track DIRTRK, sector DIRST) through the internal read channel, and
;; returns the first entry. That is one in use (zero clear, INDEX and DIRSEC set) or, with DELIND set to ask for them,
;; the first deleted one; zero is set at the directory's end. DELSEC = the first deleted entry's sector. On entry:
;; SRRE reads the sector of the entry last returned again, and goes on from it; SEARCH returns the entry after the
;; last returned.
;; Out: zero = clear when an entry is returned, DIRBUF = the entry
SRCHST:
    LDY #0
    STY DELSEC
    DEY
    STY ENTFND
    LDA DIRTRK
    STA TRACK
    LDA DIRST
    STA SECTOR
    STA LSTBUF
    JSR OPNIRD

;; Zero set (the end) when the last block is used up.
SR10:
    LDA LSTBUF
    BNE SR15
    RTS

;; Eight entries; LSTBUF = the block's link track.
SR15:
    LDA #7
    STA FILCNT
    LDA #0
    JSR DRDBYT
    STA LSTBUF

;; The entry at the pointer: type 0 is a deleted one, noted in DELSEC the first time, and returned if DELIND asks for
;; deleted entries.
SR20:
    JSR GETPNT
    DEC FILCNT
    LDY #0
    LDA (DIRBUF),Y
    BNE SR30
    LDA DELSEC
    BNE SEARCH
    JSR CURBLK
    LDA SECTOR
    STA DELSEC
    LDA DIRBUF
    LDX DELIND
    STA DELIND
    BEQ SEARCH
    RTS

;; An entry in use: returned, unless DELIND = 1 asks only for deleted ones.
SR30:
    LDX #1
    CPX DELIND
    BNE SR50
    BEQ SEARCH

;; Reads the sector of the entry last returned (DIRSEC) again, and goes on from it (INDEX); used by FFRE and the
;; validate code.
SRRE:
    LDA DIRTRK
    STA TRACK
    LDA DIRSEC
    STA SECTOR
    JSR OPNIRD
    LDA INDEX
    JSR SETPNT

;; The entry after the last returned, ENTFND set to $FF (no match).
SEARCH:
    LDA #$FF
    STA ENTFND
    LDA FILCNT
    BMI SR40
    LDA #32
    JSR INCPTR
    JMP SR20

;; The block's eighth entry was the last: the next block (NXTBUF).
SR40:
    JSR NXTBUF
    JMP SR10

;; INDEX and DIRSEC = the entry's place; zero clear.
SR50:
    LDA DIRBUF
    STA INDEX
    JSR CURBLK
    LDA SECTOR
    STA DIRSEC
    RTS

;; Gets a changed disk (bit 0 of WPSW) ready, unless AUTOFG turns that off: the default track and sector sizes are set
;; (PSETDEF, SETDEF) and a header is read (ITRIAL). A try that finds no disk (job results 2, 3 and $0F) sets NODRV
;; instead of initializing.
;; Out: A = NODRV, zero set when there is a usable disk
AUTOI:
    LDA AUTOFG
    BNE AUTO2
    LDA #1
    BIT WPSW
    BEQ AUTO2
    JSR PSETDEF
    JSR SETDEF
    LDA #BIT7
    STA JOBRTN
    JSR ITRIAL
    LDY #$FF
    CMP #2
    BEQ AUTO1
    CMP #3
    BEQ AUTO1
    CMP #$F
    BEQ AUTO1
    LDY #0

;; NODRV = Y; a drive with a disk is initialized. JOBRTN's bit 7 lets a job's error return here instead of ending the
;; command.
AUTO1:
    TYA
    STA NODRV
    BNE AUTO2
    LDA #BIT7
    STA JOBRTN
    JSR INITDR

;; A = NODRV, set to $FF first if bit 7 of DKORAMASK says that the disk is not in the DOS's own format.
AUTO2:
    BIT DKORAMASK
    BPL AUTO2_RETURN
    LDA #$FF
    STA NODRV
AUTO2_RETURN:
    LDA NODRV
    RTS

;; Copies the name at X in CMDBUF (to ',' or '=', at most 16 characters) into buffer Y at its pointer, then pads it
;; with shifted spaces ($A0) to A characters.
;; In: A = the field's length, X = the name's place, Y = the buffer's number
TRNAME:
    PHA
    JSR FNDLMT
    JSR TRCMBF
    PLA
    SEC
    SBC STRSIZ
    TAX
    BEQ TN20
    BCC TN20
    LDA #$A0

;; Each shifted space.
TN10:
    STA (DIRBUF),Y
    INY
    DEX
    BNE TN10

;; Returns; the field is full.
TN20:
    RTS

;; Sets DIRBUF to the pointer of buffer Y and copies CMDBUF from X up to LIMIT there, 256 characters at most.
;; In: X = the place in CMDBUF, Y = the buffer's number
;; Out: Y = the characters copied, 0 for 256
TRCMBF:
    TYA
    ASL
    TAY
    LDA a:BUFTAB,Y
    STA DIRBUF
    LDA a:BUFTAB+1,Y
    STA DIRBUF+1
    LDY #0

;; Each character.
TR10:
    LDA CMDBUF,X
    STA (DIRBUF),Y
    INY
    BEQ TR20
    INX
    CPX LIMIT
    BCC TR10

;; Returns.
TR20:
    RTS

;; Finds where the name at X ends: LIMIT = the place of the ',' or '=' that ends it, or the string's end, at most 16
;; characters on; STRSIZ = its length. X is preserved.
;; In: X = the name's place in CMDBUF
FNDLMT:
    LDA #0
    STA STRSIZ
    TXA
    PHA

;; Each character.
FL05:
    LDA CMDBUF,X
    CMP #','
    BEQ FL10
    CMP #'='
    BEQ FL10
    INC STRSIZ
    INX
    LDA #15
    CMP STRSIZ
    BCC FL10
    CPX CMDSIZ
    BCC FL05

;; LIMIT set; X back.
FL10:
    STX LIMIT
    PLA
    TAX
    RTS

;; Builds the directory listing's next line in NAMBUF (GNSUB), keeping SA and LINDX across it.
;; Out: carry = clear after the last line
GETNAM:
    LDA SA
    PHA
    LDA LINDX
    PHA
    JSR GNSUB
    PLA
    STA LINDX
    PLA
    STA SA
    RTS

;; Builds the next line on the internal read channel: the next entry's line or, after the last, the blocks-free line
;; (carry clear).
;; Out: carry = clear after the last line
GNSUB:
    LDA #IRSA
    STA SA
    JSR FNDRCH
    JSR GETPNT
    LDA ENTFND
    BPL GN05
    JSR MSGFRE
    CLC
    RTS

;; An entry: DRVFLG 0 means its line.
GN05:
    LDA DRVFLG
    BEQ GN10

;; DRVFLG counts down to the header line. A second drive's lines would follow here on a two-drive unit; on the 1581 it
;; is 31 SYNTAX ERROR.
GN050:
    DEC DRVFLG
    BNE GN051
    JMP BCERR

;; A drive's header line (NEWDIR), with DRVFLG and the line number's high byte cleared; carry set.
GN051:
    LDA #0
    STA NBTEMP+1
    STA DRVFLG
    JSR NEWDIR
    SEC
    RTS

;; A file's line: the blocks (entry bytes 28 and 29) as its line number in NBTEMP, and X where the file type ends, one
;; place less for 10 or more blocks and another for 100 or more, so that the columns line up.
GN10:
    LDX #DIRLEN
    LDY #29
    LDA (DIRBUF),Y
    STA NBTEMP+1
    BEQ GN12
    LDX #DIRLEN-2

;; The low byte of the block count.
GN12:
    DEY
    LDA (DIRBUF),Y
    STA NBTEMP
    CPX #DIRLEN-2
    BEQ GN14
    CMP #10
    BCC GN14
    DEX
    CMP #100
    BCC GN14
    DEX

;; NAMBUF blanked; the entry's type byte: '<' after a locked file (bit 6), then its three letters from TYPLST, TP1LST
;; and TP2LST.
GN14:
    JSR BLKNB
    LDA (DIRBUF),Y
    PHA
    ASL
    BPL GN15
    LDA #'<'
    STA NAMBUF+1,X

;; The type's three letters, backwards.
GN15:
    PLA
    AND #$F
    TAY
    LDA TP2LST,Y
    STA NAMBUF,X
    DEX
    LDA TP1LST,Y
    STA NAMBUF,X
    DEX
    LDA TYPLST,Y
    STA NAMBUF,X
    DEX
    DEX
    BCS GN20
    LDA #'*'
    STA NAMBUF+1,X

;; A '*' before the type of a file never closed (bit 7 clear), a space, then the 16 characters of the name, backwards.
GN20:
    LDA #$A0
    STA NAMBUF,X
    DEX
    LDY #18

;; Each character, from the 16th.
GN22:
    LDA (DIRBUF),Y
    STA NAMBUF,X
    DEX
    DEY
    CPY #3
    BCS GN22
    LDA #'"'
    STA NAMBUF,X

;; A '"' before the name, then a search for its end: a shifted space, a '"' or the line's end.
GN30:
    INX
    CPX #$20
    BCS GN35
    LDA NAMBUF,X
    CMP #'"'
    BEQ GN35
    CMP #$A0
    BNE GN30

;; The closing '"'.
GN35:
    LDA #'"'
    STA NAMBUF,X

;; Bit 7 off for the rest, so shifted spaces print as spaces.
GN37:
    INX
    CPX #$20
    BCS GN40
    LDA #$7F
    AND NAMBUF,X
    STA NAMBUF,X
    BPL GN37

;; The next matching entry (FNDFIL); carry set.
GN40:
    JSR FNDFIL
    SEC
    RTS

;; Fills the NBSIZ bytes of NAMBUF with spaces.
BLKNB:
    LDY #NBSIZ
    LDA #$20

;; Each byte, from the last.
BLKNB1:
    STA NAMBUF-1,Y
    DEY
    BNE BLKNB1
    RTS

;; Builds the listing's header line from the disk's name in track DIRTRK, sector 0 (RDDIR): 0 as the line number,
;; reverse on ($12), then the name in quotes, the ID and the format, with shifted spaces shown as spaces.
NEWDIR:
    JSR AUTOI
    JSR RDDIR
    JSR BLKNB
    LDA #$FF
    STA TEMP
    LDA #0
    STA NBTEMP
    STA NBTEMP+1
    LDX JOBNUM
    LDA BUFIND,X
    STA DIRBUF+1
    LDA DSKNAM
    STA DIRBUF
    LDY #22

;; Each byte down to the first: a shifted space becomes a space.
ND15:
    LDA (DIRBUF),Y
    CMP #$A0
    BNE ND20
    LDA #$20

;; Into NAMBUF+2 on.
ND20:
    STA NAMBUF+2,Y
    DEY
    BPL ND15
    LDA #$12
    STA NAMBUF
    LDA #'"'
    STA NAMBUF+1
    STA NAMBUF+18
    LDA #$20
    STA NAMBUF+19
    RTS

;; Builds the line BLOCKS FREE. in NAMBUF, with the free count as its line number (NUMFRE).
MSGFRE:
    JSR BLKNB
    LDY #MSGLEN-1

;; Each character, from the last.
MSG1:
    LDA FREMSG,Y
    STA NAMBUF,Y
    DEY
    BPL MSG1
    JMP NUMFRE

;; The text BLOCKS FREE., MSGLEN characters.
FREMSG:
    .byte "BLOCKS FREE."

;; S: scratches (deletes) files. A type filter (FS1SET), then each matching entry, unless its file is open or locked
;; (bit 6): the entry is cleared and written, a relative file's side-sector chain freed, then the file's chain, unless
;; the file was never closed. A partition's blocks are freed one by one, as nothing links them. Ends with message 01,
;; FILES SCRATCHED, TRACK the count.
SCRTCH:
    JSR FS1SET
    JSR ALLDRS
    JSR OPTSCH
    LDA #0
    STA R0
    JSR FFST
    BMI SC30

;; An entry that matches: one that is open or locked is left. For a partition (type PARTYP) its first block comes from
;; the entry and its length from bytes 28 and 29 into LO and HI; each block is checked and freed until CALCPAR has
;; counted them down, then SCRTCH_PATCH ends it.
SC15:
    JSR TSTCHN
    BCC SC25
    LDY #0
    LDA (DIRBUF),Y
    STA LO
    AND #$40
    BNE SC25
    JSR DELDIR
    LDA LO
    AND #TYPMSK
    CMP #PARTYP
    BNE SC16
    INY
    LDA (DIRBUF),Y
    STA TRACK
    INY
    LDA (DIRBUF),Y
    STA SECTOR
    LDY #$1C
    LDA (DIRBUF),Y
    STA LO
    INY
    LDA (DIRBUF),Y
    STA HI
SC15_FREE_BLOCK:
    JSR TSCHK
    JSR FRETS
    JSR CALCPAR
    BNE SC15_FREE_BLOCK
    JMP SCRTCH_PATCH

;; A file: byte 19, its first side sector's track, is not 0 for a relative one, whose side sectors are freed first.
SC16:
    LDY #19
    LDA (DIRBUF),Y
    BEQ SC17
    STA TRACK
    INY
    LDA (DIRBUF),Y
    STA SECTOR
    JSR DELFIL

;; The file's own chain from FILTRK and FILSEC, unless PATTYP's bit 5 says it was never closed.
SC17:
    LDX ENTFND
    LDA #$20
    AND PATTYP,X
    BNE SC20
    LDA FILTRK,X
    STA TRACK
    LDA FILSEC,X
    STA SECTOR
    JSR DELFIL

;; R0, the count, up one.
SC20:
    INC R0

;; The next match (FFRE).
SC25:
    JSR FFRE
    BPL SC15

;; TRACK = the count; on to SCREND with message 1.
SC30:
    LDA R0
    STA TRACK
    LDY #0
    LDA #1
    JMP SCREND

;; Frees a file's blocks from TRACK and SECTOR along their links: each is freed in the BAM and read for the next link,
;; on the internal read channel. At the last block the BAM is written out and the channel freed.
;; In: TRACK = the file's first track, SECTOR = its first sector
DELFIL:
    JSR FRETS
    JSR OPNIRD

;; Reads the block's link; track 0 ends the file.
DEL1:
    LDA #0
    JSR SETPNT
    JSR RDBYT
    STA TRACK
    JSR RDBYT
    STA SECTOR
    LDA TRACK
    BNE DEL2
    JSR MAPOUT
    JMP FRECHN

;; Frees the next block and reads it.
DEL2:
    JSR FRETS
    JSR NXTBUF
    JMP DEL1

;; Gives the directory entry at DIRBUF type 0 (deleted), and writes its sector and waits for it.
;; In: DIRBUF = the entry
DELDIR:
    LDY #0
    TYA
    STA (DIRBUF),Y
    JSR WRTOUT
    JMP WATJOB

;; Formats the disk, or the current partition's tracks, with the controller's own job. The head is restored first, and
;; FILLBYTE is 0 while the job runs, so the data blocks are filled with zeros. A result of 2 or more goes to the error
;; handler.
FORMAT:
    LDA STARTRK
    STA TRACK
    LDA #0
    STA SECTOR
    JSR SETH
    JSR PSETDEF
    LDA #RESTORE_DV
    JSR STROBE_CONTROLLER
    LDY FILLBYTE
    LDA #0
    STA FILLBYTE
    LDA #FORMATDK_DV
    JSR STROBE_CONTROLLER
    STY FILLBYTE
    CMP #2
    BCC FORMAT_RETURN
    JMP ERROR
FORMAT_RETURN:
    RTS

;; C: copies files. The BAM in memory is dropped (the first byte of BAM1 is cleared, so it is read again) and the
;; channels are freed, the ':' is found (without one, 31 SYNTAX ERROR), and the names are parsed; one destination name
;; without patterns is needed, else error 30; then COPY.
;; Errors: 30 = SYNTAX ERROR, the names' shape is wrong; 31 = SYNTAX ERROR, no ':'; 34 = SYNTAX ERROR, a ',' before
;; the ':'.
DSKCPY:
    LDA #0
    STA BAM1
    LDA #LXINT
    STA LINUSE
    JSR PRSCLN
    BNE DSK10
    JMP CMER

;; The names. When none of IMAGE's bits 6, 4, 2 and 0 is set (one destination, one source) the destination may not
;; start with '*'.
DSK10:
    JSR TC30
    JSR ALLDRS
    LDA IMAGE
    AND #%01010101
    BNE DSK30
    LDX FILTBL
    LDA CMDBUF,X
    CMP #'*'
    BNE DSK30

;; 30 SYNTAX ERROR.
DSK20:
    LDA #BADSYN
    JMP CMDERR

;; Only bits 5, 2 and 1 of IMAGE may be set.
DSK30:
    LDA IMAGE
    AND #%11011001
    BNE DSK20

;; Looks the names up. With two or more sources, the first of which is the destination itself (same entry sector and
;; index), the rest are appended to it; a relative file or a program cannot be (64 FILE TYPE MISMATCH). Otherwise CY
;; makes a new file. Then ENDCMD. Errors: 62 = FILE NOT FOUND, a source is missing (through CHKIN); 63 = FILE EXISTS,
;; a destination exists (through CHKIO); 64 = FILE TYPE MISMATCH, the destination to append to is a relative file or a
;; program.
COPY:
    JSR LOOKUP
    LDA F2CNT
    CMP #3
    BCC COP10
    LDA FILDRV
    CMP FILDRV+1
    BNE COP10
    LDA ENTIND
    CMP ENTIND+1
    BNE COP10
    LDA ENTSEC
    CMP ENTSEC+1
    BNE COP10
    JSR CHKIN
    LDA #1
    STA F2PTR
    JSR OPIRFL
    JSR TYPFIL
    BCS COP01
    CMP #PRGTYP
    BNE COP05

;; 64 FILE TYPE MISMATCH.
COP01:
    LDA #MISTYP
    JSR CMDERR

;; Append: the destination's channel is moved from the internal read address to the write one, positioned at its end,
;; then CY10 goes on from the second source.
COP05:
    LDA #IWSA
    STA SA
    LDA LINTAB+IRSA
    STA LINTAB+IWSA
    LDA #$FF
    STA LINTAB+IRSA
    JSR APPEND
    LDX #2
    JSR CY10
    JMP ENDCMD

;; An ordinary copy: CY, then ENDCMD.
COP10:
    JSR CY
    JMP ENDCMD

;; Makes a new file from the sources. The sources must exist and the destination not (CHKIO); the destination is
;; opened on the internal write channel and added to the directory; then each source is copied. On entry: CY10 copies
;; the sources from X (the first) to F2CNT-1.
CY:
    JSR CHKIO
    JSR OPNIWR
    JSR ADDFIL
    LDX F1CNT

;; For each source from X to F2CNT-1: it is opened (OPIRFL), a relative one's records are made first (CYEXT), then its
;; bytes are put to the write channel; the write channel is closed after the last.
;; In: X = the first source
CY10:
    STX F2PTR
    JSR OPIRFL
    LDA #IRSA
    STA SA
    JSR FNDRCH
    JSR TYPFIL
    BNE CY10A
    JSR CYEXT

;; EOIFLG = EOISND, 'not the end'.
CY10A:
    LDA #EOISND
    STA EOIFLG
    JMP CY20

;; The byte to the write channel.
CY15:
    JSR PIBYTE

;; The next byte (GIBYTE), until the last-record flag is set.
CY20:
    JSR GIBYTE
    LDA #LRF
    JSR TSTFLG
    BEQ CY15
    JSR TYPFIL
    BEQ CY30
    JSR PIBYTE

;; The next source, if any; else the copy's channel and file are closed.
CY30:
    LDX F2PTR
    INX
    CPX F2CNT
    BCC CY10
    LDA #IWSA
    STA SA
    JMP CLSCHN

;; Opens source F2PTR for reading on the internal channel: its entry (the directory track, ENTSEC, ENTIND), TYPE from
;; PATTYP, then OPREAD. The pointer is set to 2, the first data byte, or for a relative file to 1, as RDREL moves it
;; on before it reads.
OPIRFL:
    LDX F2PTR
    LDA DIRTRK
    STA TRACK
    LDA ENTSEC,X
    STA SECTOR
    JSR OPNIRD
    LDX F2PTR
    LDA ENTIND,X
    JSR SETPNT
    LDX F2PTR
    LDA PATTYP,X
    AND #TYPMSK
    STA TYPE
    LDA #0
    STA REC
    JSR OPREAD
    LDY #1
    JSR TYPFIL
    BEQ OPIR10
    INY

;; The pointer to Y.
OPIR10:
    TYA
    JMP SETPNT

;; Reads the next byte of the internal read channel into DATA; falls into GCBYTE.
GIBYTE:
    LDA #IRSA
    STA SA

;; The same from the channel SA selects (the append code comes here): DATA = the byte, EOIFLG = 0 if it was the last,
;; and, when it was the last of a file that is not relative, the channel's last-record flag is set.
;; Out: DATA = the byte, EOIFLG = 0 if it was the last
GCBYTE:
    JSR GBYTE
    STA DATA
    LDX LINDX
    LDA CHNRDY,X
    AND #EOISND
    STA EOIFLG
    BNE GIB20
    JSR TYPFIL
    BEQ GIB20
    LDA #LRF
    JSR SETFLG

;; Returns.
GIB20:
    RTS

;; A relative source: finds the last side sector of the source and of the copy, then adds records to the copy (ADDR1)
;; until it is as long as the source. A file with a super side sector has a group number too, kept with the rest.
CYEXT:
    JSR SSEND
    JSR HUGEREL
    BNE CYEXT1
    LDA GRPNUM
    PHA

;; The place in the last side sector, then the copy's own end.
CYEXT1:
    LDA SSIND
    PHA
    LDA SSNUM
    PHA
    LDA #IWSA
    STA SA
    JSR FNDWCH
    JSR ADRELS
    STA RELPTR
    PLA
    STA SSNUM
    PLA
    STA SSIND
    JSR HUGEREL
    BNE CYEXT2
    PLA
    STA GRPNUM

;; On to ADDR1, which adds the records.
CYEXT2:
    JMP ADDR1

;; R: renames a file. Both names are looked up; the old name must exist and the new not (CHKIO). The old entry's
;; sector is read, the new name written over the old (16 characters, padded), and the sector written back. Errors: 62
;; = FILE NOT FOUND, the old name does not exist; 63 = FILE EXISTS, the new name does.
RENAME:
    JSR ALLDRS
    LDA FILDRV+1
    AND #1
    STA FILDRV+1
    CMP FILDRV
    BEQ RN10
    ORA #$80

;; FILDRV set; both names looked up.
RN10:
    STA FILDRV
    JSR LOOKUP
    JSR CHKIO
    LDA ENTSEC+1
    STA SECTOR
    JSR RDAB
    JSR WATJOB
    LDA ENTIND+1
    CLC
    ADC #3
    JSR SETPNT
    JSR GETACT
    TAY
    LDX FILTBL
    LDA #16
    JSR TRNAME
    JSR WRTOUT
    JSR WATJOB
    JMP ENDCMD

;; Checks the sources of a copy or rename. TYPE = the first source's type; each source, F2CNT-1 down to F1CNT, must
;; have been found (FILTRK not 0).
;; Out: X = F1CNT - 1
;; Errors: 62 = FILE NOT FOUND, a source was not found.
CHKIN:
    LDA PATTYP+1
    AND #TYPMSK
    STA TYPE
    LDX F2CNT

;; Each source.
CK10:
    DEX
    CPX F1CNT
    BCC CK20
    LDA FILTRK,X
    BNE CK10
    LDA #FLNTFD
    JMP CMDERR

;; All found.
CK20:
    RTS

;; Checks the sources (CHKIN), then each destination name, F1CNT-1 down to 0, which must not exist. Errors: 62 = FILE
;; NOT FOUND, a source was not found; 63 = FILE EXISTS, a destination exists.
CHKIO:
    JSR CHKIN

;; A name found is the error.
CK25:
    LDA FILTRK,X
    BEQ CK30
    LDA #FLEXST
    JMP CMDERR

;; The next name down.
CK30:
    DEX
    BPL CK25
    RTS

;; M-R, M-W and M-E: reads, writes or executes drive memory. The '-' must be character 1, else 31 SYNTAX ERROR; the
;; address comes from characters 3 and 4 into TEMP. M-R reads, M-W writes from character 6 on (character 5 is the
;; count), M-E jumps to the address. M-W returns to the idle loop with the error channel as PARSXQ set it, 00 OK. M-R
;; with a count points the error channel at the memory (CB+2 and +3, LSTCHR+ERRCHN); with one byte it sends DATA and
;; then a RETURN. M-E returns only if the user's code does. Reached through the command table. Errors: 31 = SYNTAX
;; ERROR, no '-' or a letter other than R, W or E.
MEM:
    LDA CMDBUF+1
    CMP #'-'
    BNE CMER
    LDA CMDBUF+3
    STA TEMP
    LDA CMDBUF+4
    STA TEMP+1
    LDY #0
    LDA CMDBUF+2
    CMP #'R'
    BEQ MEMRD
    CMP #'W'
    BEQ MEMWRT
    CMP #'E'
    BNE CMER
    JMP (TEMP)

;; M-R: the byte at the address goes into DATA. With a count (character 5) of 0 or 2 or more, the error channel's
;; pointer is set to the address plus one (only the low byte moves, so an address ending $FF wraps in its page) and
;; its last byte to the address plus the count less one (0 gives 256 bytes), so the bytes are read on channel 15
;; straight from memory. A count of 1, or none, takes M30.
MEMRD:
    LDA (TEMP),Y
    STA DATA
    LDA CMDSIZ
    CMP #6
    BCC M30
    LDX CMDBUF+5
    DEX
    BEQ M30
    TXA
    CLC
    ADC TEMP
    INC TEMP
    STA LSTCHR+ERRCHN
    LDA TEMP
    STA CB+2
    LDA TEMP+1
    STA CB+3
    JMP GE20

;; One byte: GE15 resets the error channel's pointer to its buffer less one, and GE20 makes DATA ready to talk.
M30:
    JSR FNDRCH
    JMP GE15

;; 31 SYNTAX ERROR.
CMER:
    LDA #BADCMD
    JMP CMDERR

;; M-W: copies the bytes of the command from character 6 on to the address, as many as character 5 says (a count of 0
;; writes one, the loop being a do-while). Then returns to the idle loop without ENDCMD.
MEMWRT:
    LDA CMDBUF+6,Y
    STA (TEMP),Y
    INY
    CPY CMDBUF+5
    BCC MEMWRT
    RTS

;; U: U0 is a burst command. Its third character goes into SWITCH and its low five bits pick the routine from CMDTBB,
;; which runs with interrupts off and FSFLAG's clock bit cleared. A command of two characters only goes to USRINT,
;; which returns without ENDCMD. Any other letter runs its entry in the user jump table (USREXC). These end with
;; ENDCMD.
USER:
    LDY CMDBUF+1
    CPY #'0'
    BNE US10
    LDA CMDSIZ
    CMP #3
    BCC USRINT
    SEI
    LDA CMDBUF+2
    STA SWITCH
    AND #$1F
    TAX
    ASL
    TAY
    LDA CMDTBB,Y
    STA IP
    LDA CMDTBB+1,Y
    STA IP+1
    JSR SETLDS
    LDA FSFLAG
    AND #ALL-CLKIN
    STA FSFLAG
    JSR BURST_DOIT
    JMP ENDCMD

;; Jumps through IP, the burst routine's address.
BURST_DOIT:
    JMP (IP)

;; U0 alone, and start-up: sets USRJMP to UBLOCK, the ROM's own user jump table.
USRINT:
    LDA #<UBLOCK
    STA USRJMP
    LDA #>UBLOCK
    STA USRJMP+1

;; A bare RTS: the handler for the burst command slots that have no function.
UNUSED:
    RTS

;; The entry for the character, then ENDCMD.
US10:
    JSR USREXC
    JMP ENDCMD

;; Jumps through entry ((Y-1) and 15) of the table at USRJMP, by the command's character: U1 or UA the first, U2 the
;; second, up to U9 or UI the ninth, U: or UJ the tenth.
;; In: Y = the command's second character
USREXC:
    DEY
    TYA
    AND #$F
    ASL
    TAY
    LDA (USRJMP),Y
    STA IP
    INY
    LDA (USRJMP),Y
    STA IP+1
    JMP (IP)

;; OPEN "#": makes a direct-access channel for the block commands. A changed disk is initialized first (SA kept across
;; it); "#" alone takes any free buffer, "#n" buffer n, 0 to 7, if it is free, else 70 NO CHANNEL. The OPEN code jumps
;; here; it ends through ENDCMD. Errors: 70 = NO CHANNEL, the buffer is taken or does not exist.
OPNBLK:
    LDA SA
    PHA
    JSR AUTOI
    PLA
    STA SA
    LDX CMDSIZ
    DEX
    BNE OB10
    LDA #1
    JSR GETRCH
    JMP OB30

;; 70 NO CHANNEL.
OB05:
    LDA #NOCHNL
    JMP CMDERR

;; "#n": n from character 1 (parsed by BP05) into FILSEC; it is marked used in BUFUSE if it was free.
OB10:
    LDY #1
    JSR BP05
    LDX FILSEC
    CPX #BFCNT+1
    BCS OB05
    LDA #0
    STA TEMP
    SEC

;; The buffer's bit in TEMP.
OB15:
    ROL TEMP
    DEX
    BPL OB15
    LDA TEMP
    AND BUFUSE
    BNE OB05
    LDA TEMP
    ORA BUFUSE
    STA BUFUSE
    LDA #0
    JSR GETRCH
    LDX LINDX
    LDA FILSEC
    STA BUF0,X
    TAX
    LDA #0
    STA JOBS,X
    STA LSTJOB,X

;; The channel is set up: LINTAB bit 6 (reads and writes), LSTCHR $FF, ready to talk and listen, the buffer's number
;; as the first byte to read, the pointer at 1, the direct type. Then ENDCMD.
OB30:
    LDX SA
    LDA LINTAB,X
    ORA #$40
    STA LINTAB,X
    LDY LINDX
    LDA #$FF
    STA LSTCHR,Y
    LDA #RNDRDY
    STA CHNRDY,Y
    LDA a:BUF0,Y
    STA CHNDAT,Y
    ASL
    TAX
    LDA #1
    STA BUFTAB,X
    LDA #DIRTYP+DIRTYP
    STA a:FILTYP,Y
    JMP ENDCMD

; B-: the block commands. It finds the '-', looks the next letter up in BCTAB (no ',' before it, else 30 SYNTAX ERROR;
; not there, 31), sets CMDNUM to its index with bit 7, parses the parameters (BLKPAR), and jumps to its handler.
; Reached through the command table. Errors: 30 = SYNTAX ERROR, a ',' before the '-' or too many numbers; 31 = SYNTAX
; ERROR, no '-' or an unknown letter.
BLOCK:
    LDY #0
    LDX #0
    LDA #'-'
    JSR PARSE
    BNE BLK40

;; 31 SYNTAX ERROR (no '-' or an unknown letter).
BLK10:
    LDA #BADCMD
    JMP CMDERR

;; 30 SYNTAX ERROR. BLKPAR comes here too, with too many numbers.
BLK30:
    LDA #BADSYN
    JMP CMDERR

;; The '-': no ',' before it, then the letter after.
BLK40:
    TXA
    BNE BLK30
    LDX #NBCMDS-1
    LDA CMDBUF,Y

;; Each letter, from the last.
BLK50:
    CMP BCTAB,X
    BEQ BLK60
    DEX
    BPL BLK50
    BMI BLK10

;; The handler from BCJMP into TEMP, and jumps there.
BLK60:
    TXA
    ORA #$80
    STA CMDNUM
    JSR BLKPAR
    LDA CMDNUM
    ASL
    TAX
    LDA BCJMP+1,X
    STA TEMP+1
    LDA BCJMP,X
    STA TEMP
    JMP (TEMP)

;; Parses the numbers after ':', or from character 3 without one, separated by spaces, commas or cursor-rights ($1D),
;; each into the parameter list (ASCHEX); F1CNT counts them. A fifth number is 30 SYNTAX ERROR. On entry: BP05 starts
;; from character Y (OPNBLK comes here for "#n"). Errors: 30 = SYNTAX ERROR, too many numbers.
BLKPAR:
    LDY #0
    LDX #0
    LDA #':'
    JSR PARSE
    BNE BP05
    LDY #3

;; From character Y (OPNBLK comes here for "#n").
BP05:
    LDA CMDBUF,Y
    CMP #' '
    BEQ BP10
    CMP #29
    BEQ BP10
    CMP #','
    BNE BP20

;; Past a separator; at the string's end, returns.
BP10:
    INY
    CPY CMDSIZ
    BCC BP05
    RTS

;; A number, then the next.
BP20:
    JSR ASCHEX
    INC F1CNT
    LDY F2PTR
    CPX #MXFILS-1
    BCC BP10
    BCS BLK30

;; Reads the decimal number at Y (its last three digits count; any of $30-$3F is a digit, by its low four bits) into
;; FILSEC,X (low) and FILTRK,X (high) at X = F1CNT; F2PTR = the place after it.
;; In: Y = the number's place in CMDBUF
ASCHEX:
    LDA #0
    STA TEMP
    STA TEMP+1
    STA TEMP+3
    LDX #$FF

;; Each digit, the earlier ones moved up through TEMP, TEMP+1 and TEMP+2.
AH10:
    LDA CMDBUF,Y
    CMP #$40
    BCS AH20
    CMP #$30
    BCC AH20
    AND #$F
    PHA
    LDA TEMP+1
    STA TEMP+2
    LDA TEMP
    STA TEMP+1
    PLA
    STA TEMP
    INY
    CPY CMDSIZ
    BCC AH10

;; F2PTR = Y; the digits times their place values are summed.
AH20:
    STY F2PTR
    CLC
    LDA #0

;; Each place, units first, then tens and hundreds.
AH30:
    INX
    CPX #3
    BCS AH40
    LDY TEMP,X

;; Adds the place value once per unit of the digit, carrying into TEMP+3.
AH35:
    DEY
    BMI AH30
    ADC DECTAB,X
    BCC AH35
    CLC
    INC TEMP+3
    BNE AH35

;; Into the parameter list at F1CNT.
AH40:
    PHA
    LDX F1CNT
    LDA TEMP+3
    STA FILTRK,X
    PLA
    STA FILSEC,X
    RTS

;; 1, 10, 100: the decimal places.
DECTAB:
    .byte 1,10,100

;; B-F drive track sector: checks the block (BLKTST) and frees it in the BAM. Then ENDSAV.
BLKFRE:
    JSR AUTOI
    JSR BLKTST
    JSR FRETS
    JMP ENDSAV

;; B-A drive track sector: a free block is allocated; a used one is 65 NO BLOCK with the next free block after it in
;; the message, or track and sector 0 when none is left. Errors: 65 = NO BLOCK, the block is in use.
BLKALC:
    JSR AUTOI
    JSR BLKTST
    LDA SECTOR
    PHA
    JSR GETSEC
    BEQ BA15
    PLA
    CMP SECTOR
    BNE BA30
    JSR WUSED
    JMP ENDSAV

;; None free above it on this track: the sector off the stack.
BA15:
    PLA

;; Sector 0 of each later track, up to MAXTRK, for a free one.
BA20:
    LDA #0
    STA SECTOR
    INC TRACK
    LDA TRACK
    CMP MAXTRK
    BCS BA40
    JSR GETSEC
    BEQ BA20

;; 65 NO BLOCK, with the free block's track and sector (CMDER2 keeps them).
BA30:
    LDA #NOBLK
    JSR CMDER2

;; 65 NO BLOCK, track and sector 0.
BA40:
    LDA #NOBLK
    JSR CMDERR

;; Checks the channel and the block (BKOTST), and reads it into the channel's buffer (DRTRD).
BLKRD2:
    JSR BKOTST
    JMP DRTRD

;; Returns the channel's byte at its pointer, without moving it; Y = LINDX.
;; Out: A = the byte
GETSIM:
    JSR GETPRE
    LDA (BUFTAB,X)
    RTS

;; Fetches the block (BLKRD2) and falls into BLKRD4.
BLKRD3:
    JSR BLKRD2

;; Puts the block's first byte into LSTCHR, the last byte to read, and makes the channel ready.
;; Out: Y = the channel
BLKRD4:
    LDA #0
    JSR SETPNT
    JSR GETSIM
    STA LSTCHR,Y
    LDA #RNDRDY
    STA CHNRDY,Y
    RTS

;; B-R channel drive track sector: reads the block, from byte 1 to the count in byte 0. Then ENDCMD.
BLKRD:
    JSR BLKRD3
    JSR RNGET1
    JMP ENDCMD

;; B-shifted-R channel drive track sector: U1, but the track and sector are not checked.
XUBLKRD:
    JSR XBKOTST
    JSR DRTRD
    JSR BLKRD4
    JMP UBLKRD1

;; U1 (the first entry of UBLOCK): the parameters (USER does not parse them) and the block.
UBLKRD:
    JSR BLKPAR
    JSR BLKRD3

;; All 256 bytes can be read, from byte 0: LSTCHR = $FF. Then ENDCMD.
UBLKRD1:
    LDA LSTCHR,Y
    STA CHNDAT,Y
    LDA #$FF
    STA LSTCHR,Y
    JMP ENDCMD

;; B-W channel drive track sector: byte 0 = the channel's pointer less one (the bytes written, at least 1), the block
;; written, the channel's next byte made ready. Then ENDCMD.
BLKWT:
    JSR BKOTST
    JSR GETPNT
    TAY
    DEY
    CMP #2
    BCS BW10
    LDY #1

;; The count into byte 0.
BW10:
    LDA #0
    JSR SETPNT
    TYA
    JSR PUTBYT
    TXA
    PHA
    JSR DRTWRT
    PLA
    TAX
    LDY LINDX
    JMP BLKP4

;; B-shifted-W channel drive track sector: U2, but the track and sector are not checked.
XUBLKWT:
    JSR XBKOTST
    JMP UBLKWT1

;; U2 (the second entry of UBLOCK): the parameters, then the buffer written as it is.
UBLKWT:
    JSR BLKPAR
    JSR BKOTST

;; Writes the block, then ENDCMD.
UBLKWT1:
    JSR DRTWRT
    JMP ENDCMD

;; B-E channel drive track sector: the block is read into the channel's buffer and called at its first byte; then
;; ENDCMD.
BLKEXC:
    JSR BLKRD2
    LDA #0
    STA TEMP
    LDX JOBNUM
    LDA BUFIND,X
    STA TEMP+1
    JSR BE10
    JMP ENDCMD

;; JMP (TEMP), which the JSR before it makes a call.
BE10:
    JMP (TEMP)

;; B-P channel position: sets the channel's buffer pointer to the position and makes its byte ready to read.
BLKPTR:
    JSR BUFTST
    LDA JOBNUM
    ASL
    TAX
    LDA FILSEC+1
    STA BUFTAB,X
    JSR GETPRE

;; Makes the byte at the pointer ready, then ENDCMD.
BLKP4:
    JSR RNGET2
    JMP ENDCMD

;; Takes the next parameter (F1PTR, moved on) as a channel: 2 to 14 with an open channel, else 70 NO CHANNEL. SA and
;; JOBNUM, its buffer, are set. Errors: 70 = NO CHANNEL.
BUFTST:
    LDX F1PTR
    INC F1PTR
    LDA FILSEC,X
    TAY
    DEY
    DEY
    CPY #$D
    BCC BT20

;; 70 NO CHANNEL.
BT15:
    LDA #NOCHNL
    JMP CMDERR

;; SA set and the channel found.
BT20:
    STA SA
    JSR FNDRCH
    BCS BT15
    JSR GETACT
    STA JOBNUM
    RTS

;; Finds the block command's channel (BUFTST); falls into BLKTST.
BKOTST:
    JSR BUFTST

;; Reads the block's place from the parameters at F1PTR, past the drive number: TRACK and SECTOR, checked by TSCHK.
;; Then the LED is lit. Errors: 66 = ILLEGAL TRACK OR SECTOR, through TSCHK.
BLKTST:
    LDX F1PTR
    LDA FILSEC+2,X
    STA SECTOR
    LDA FILSEC+1,X
    STA TRACK
    JSR TSCHK
    JMP SETLDS

;; The same for the unchecked commands: the channel, TRACK and SECTOR, and JOBRTN's bit 6, which makes the next job
;; skip the check of its track and sector.
XBKOTST:
    JSR BUFTST
    LDX F1PTR
    LDA FILSEC+2,X
    STA SECTOR
    LDA FILSEC+1,X
    STA TRACK
    JSR SETLDS
    LDA #BIT6
    STA JOBRTN
    RTS

;; Marks buffers as used in BUFUSE. JALLOCBUF is its entry for programs in the drive.
;; In: A = the buffers' bits
ALLOCBUF:
    ORA BUFUSE
    STA BUFUSE
    RTS

;; The block commands' letters: A, F, R, W, E, P, then shifted R, shifted W, '?' and '*'.
BCTAB:
    .byte "AFRWEP",$D2,$D7,"?","*"

;; Their handlers, in BCTAB's order.
BCJMP:
    .word BLKALC
    .word BLKFRE
    .word BLKRD
    .word BLKWT
    .word BLKEXC
    .word BLKPTR
    .word XUBLKRD
    .word XUBLKWT
    .word BLKME
    .word BLKWIF

;; B-?: shows message 79, who wrote the software and designed the hardware.
BLKME:
    LDA #$79
    JMP ERRTS0

;; B-*: shows message 7A, a dedication.
BLKWIF:
    LDA #$7A
    JMP ERRTS0

;; Works out where the current channel's record lies in its relative file: its block, and the side sector and entry
;; that list that block. The record's byte offset (MULPLY) is divided by 254, the data bytes in a block; the remainder
;; plus 2 for the link is the place in the block (RELPTR). The quotient, the block's number, is divided by 120, the
;; blocks one side sector lists: the quotient is the side sector number (SSNUM) and the remainder, doubled and added
;; to 16, the entry in it (SSIND). In a file with a super side sector (FNDRE1) that number is split again.
;; In: LINDX = the channel, RECL = the record number low byte, RECH = its high byte, RS = the record sizes, RECPTR =
;; the byte in the record
;; Out: RELPTR = the place in the block, SSNUM = the side sector, SSIND = the entry in it, GRPNUM = the group, with a
;; super side sector
FNDREL:
    JSR MULPLY
    JSR DIV254
    LDA ACCUM+1
    STA RELPTR
    JSR DIV120
    INC RELPTR
    INC RELPTR
    JSR HUGEREL
    BEQ FNDRE1
    LDA RESULT
    STA SSNUM
    LDA ACCUM+1
    ASL
    CLC
    ADC #16
    STA SSIND
    RTS

;; With a super side sector: six side sectors make a group, so the side sector's number divided by 6 is the group
;; (GRPNUM), and the remainder the side sector in it.
FNDRE1:
    LDA ACCUM+1
    ASL
    CLC
    ADC #16
    STA SSIND
    JSR DIV006
    LDA ACCUM+1
    STA SSNUM
    LDA RESULT
    STA GRPNUM
    RTS

;; Multiplies out where the current channel's record starts: (record - 1) x record size + RECPTR, the byte's offset in
;; the file's data. Records 0 and 1 are both the first, offset 0. A shift-and-add multiplication: each bit of the
;; record size, low first, adds the record number, doubled once for each bit passed, to RESULT.
;; In: LINDX = the channel, RECL = the record number low byte, RECH = its high byte, RS = the record sizes, RECPTR =
;; the byte in the record
;; Out: RESULT = the offset, three bytes
;; Uses: A, X, ACCUM, TEMP
MULPLY:
    JSR ZERRES
    STA ACCUM+3
    LDX LINDX
    LDA RECL,X
    STA ACCUM+1
    LDA RECH,X
    STA ACCUM+2
    BNE MUL25
    LDA ACCUM+1
    BEQ MUL50

;; Takes 1 from the record number.
MUL25:
    LDA ACCUM+1
    SEC
    SBC #1
    STA ACCUM+1
    BCS MUL50
    DEC ACCUM+2

;; Puts the record size into TEMP, the multiplier.
MUL50:
    LDA RS,X
    STA TEMP

;; Each bit of the size, low first: a 1 adds the shifted record number to RESULT.
MUL100:
    LSR TEMP
    BCC MUL200
    JSR ADDRES

;; Doubles the record number for the next bit.
MUL200:
    JSR ACCX2
    LDA TEMP
    BNE MUL100
    LDA RECPTR
    CLC
    ADC RESULT
    STA RESULT
    BCC MUL400
    INC RESULT+1
    BNE MUL400
    INC RESULT+2

;; The byte in the record has been added: done.
MUL400:
    RTS

;; Divides RESULT by 254, the data bytes in a block: the quotient goes into RESULT, the remainder into ACCUM+1. It
;; loads the divisor and skips the other loads with BIT instructions, so DIV120 must follow it.
;; In: RESULT = the dividend, three bytes
;; Out: RESULT = the quotient, ACCUM+1 = the remainder
DIV254:
    LDA #254
    .byte SKIP2

;; Divides RESULT by 120, the blocks a side sector lists. It skips DIV006's load of 6 the same way.
;; In: RESULT = the dividend, three bytes
;; Out: RESULT = the quotient, ACCUM+1 = the remainder
DIV120:
    LDA #120
    .byte SKIP2

;; Divides RESULT by 6, the side sectors in a group, or by the divisor that DIV254 or DIV120 has loaded. It is a long
;; division of 24 steps, where the older drives took out whole 256s (128s for 120) and added back what each was over
;; the divisor.
;; In: RESULT = the dividend, three bytes
;; Out: RESULT = the quotient, ACCUM+1 = the remainder
DIV006:
    LDA #6
    STA TEMP
    LDA #0
    STA ACCUM+1
    STA ACCUM+2
    LDX #24

;; Each bit of the dividend, high first, moves into the remainder; if the divisor fits, it is taken off and the
;; quotient's new bit is 1.
DIVID1:
    ASL RESULT
    ROL RESULT+1
    ROL RESULT+2
    ROL ACCUM+1
    ROL ACCUM+2
    LDA ACCUM+1
    SEC
    SBC TEMP
    TAY
    LDA ACCUM+2
    SBC #0
    BCC DIVID2
    INC RESULT
    STA ACCUM+2
    STY ACCUM+1
DIVID2:
    DEX
    BNE DIVID1
    RTS

;; Clears RESULT's three bytes.
;; Out: A = 0, RESULT = 0
;; Keeps: X, Y
ZERRES:
    LDA #0
    STA RESULT
    STA RESULT+1
    STA RESULT+2
    RTS

;; Multiplies ACCUM+1 to +3 by 4, by doubling twice.
;; Out: carry = the bit shifted out of the top byte
ACCX4:
    JSR ACCX2

;; Multiplies ACCUM+1 to +3 by 2: clears carry, then rotates them left through it.
;; Out: carry = the bit shifted out of the top byte
ACCX2:
    CLC

;; Rotates ACCUM+1 to +3 left through carry, as a 24-bit shift.
;; In: carry = the bit that enters the low byte
;; Out: carry = the bit shifted out of the top byte
ACC200:
    ROL ACCUM+1
    ROL ACCUM+2
    ROL ACCUM+3
    RTS

;; Adds ACCUM+1 to +3 to RESULT, a byte at a time, as a 24-bit sum.
;; Out: carry = set when the sum overflows three bytes, X = 0
;; Uses: A
ADDRES:
    CLC
    LDX #$FD

;; Each byte of the sum, X counting up from $FD.
ADD100:
    LDA RESULT+3,X
    ADC ACCUM+4,X
    STA RESULT+3,X
    INX
    BNE ADD100
    RTS

;; Starts the list of channels in order of use afresh: channels 0 to 5, six entries in LRUTBL, which STLBUF reads.
;; Out: X = CMDCHN
;; Keeps: Y
LRUINT:
    LDX #0
LRUILP:
    TXA
    STA LRUTBL,X
    INX
    CPX #CMDCHN
    BNE LRUILP
    LDA #CMDCHN
    STA LRUTBL,X
    RTS

;; Makes the current channel the most recently used, by moving it to the end of LRUTBL and shifting the others down. A
;; channel the list does not hold resets it (LRUINT), which ends the routine.
;; In: LINDX = the channel
;; Uses: A, X, Y
LRUUPD:
    LDY #CMDCHN
    LDX LINDX
LRULP1:
    LDA a:LRUTBL,Y
    STX LRUTBL,Y
    CMP LINDX
    BEQ LRUEXT
    DEY
    BMI LRUINT
    TAX
    JMP LRULP1
LRUEXT:
    RTS

;; Makes the current channel's other buffer the active one, and waits for that buffer's job. A channel with one buffer
;; first gets a second, error 70 if none is free. The block the active buffer links to is then read into the second
;; buffer, so that it is ready, unless the file's last block has no link; a file being written that isn't relative
;; only swaps. Relative files use this throughout.
;; In: LINDX = the channel
;; Out: A = the job's result code
;; Keeps: TRACK, SECTOR
DBLBUF:
    JSR LRUUPD
    LDX LINDX
    LDA BUF0,X
    BMI DBLGET
    LDA BUF1,X

;; With two buffers: bit 7 of BUF0 and BUF1, set on the inactive one, changes over.
DBLGET:
    CMP #$FF
    BEQ DBL00
    LDA BUF0,X
    EOR #$80
    STA BUF0,X
    PHA
    LDA BUF1,X
    EOR #$80
    STA BUF1,X
    TAY
    PLA
    BPL DBLJMP
    TYA

;; Waits for the job of the buffer now active.
DBLJMP:
    AND #$BF
    TAX
    JMP WATJOB

;; With one buffer: a second one is asked for. Errors: 70 = NO CHANNEL, no buffer is free.
DBL00:
    LDA BUF0,X
    BPL DBLDRV
    LDA BUF1,X
DBLDRV:
    AND #$BF
    TAY
    JSR GETBUF
    BPL DBL01
    LDA #NOCHNL
    JMP CMDERR

;; The new buffer is the inactive one, in whichever of BUF0 and BUF1 was empty.
DBL01:
    LDX LINDX
    ORA #$80
    LDY BUF0,X
    BPL DBLPUT
    STA BUF0,X
    BMI DBLPT1
DBLPUT:
    STA BUF1,X

;; SECTOR and TRACK from the active buffer's link; they are put back at the end.
DBLPT1:
    LDA TRACK
    PHA
    LDA SECTOR
    PHA
    LDA #1
    STA TEMP+2
    LDA BUF0,X
    BPL DBLDRD
    LDA BUF1,X
DBLDRD:
    AND #$BF
    TAY
    LDA BUFIND,Y
    STA TEMP+3
    LDY #0
    LDA (TEMP+2),Y
    STA SECTOR
    LDA #0
    STA TEMP+2
    LDA BUF0,X
    BPL DBLDR1
    LDA BUF1,X

;; A track of 0 means there is no next block.
DBLDR1:
    AND #$BF
    TAY
    LDA BUFIND,Y
    STA TEMP+3
    LDY #0
    LDA (TEMP+2),Y
    STA TRACK
    BEQ DBL10
    JSR TYPFIL
    BEQ DBL05
    JSR TSTWRT
    BNE DBL05
    JSR TGLBUF
    JMP DBL08
