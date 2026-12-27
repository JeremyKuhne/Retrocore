; retrocore: style=strict

;; The question about a disk's error: its text, and what the user answers.

;; Sets the routine that asks what to do about an error.
;;
;; It gets the text's address in HL and that of the keys in DE, and returns the key in A: the manual's interface of
;; version 1.0. The later one, with the error, the drive, the track and the sector, isn't there.
;; In: A = 0 for none, HL = the routine
;; Out: HL = the routine before
.proc SetMessage
    OR A
    JR NZ,HaveRoutine
    LD HL,0
    HaveRoutine:
    LD DE,[AskRoutine]
    LD [AskRoutine],HL
    EX DE,HL
    RET
.endproc

;; Asks what to do about an error, if there is a routine that asks.
;; In: A = the error, C = the drive's letter, D = the track, E = the sector
;; Out: carry = set to go on, with zero = set to try again, or clear to ignore it; carry = clear for an error, with A =
;; it
.proc AskAfterError
    LD B,A
    LD HL,[AskRoutine]
    LD A,H
    OR L
    LD A,B
    JR NZ,Ask
    INC L                               ; zero = clear
    RET
    Ask:
    PUSH BC
    CALL MakeText
    PUSH HL
    LD DE,AskKeys
    PUSH DE
    LD HL,AskKeyTable
    LD BC,AskText-AskKeys
    LDIR
    POP DE
    POP HL
    PUSH DE
    CALL CallAskRoutine
    POP DE
    LD HL,AskAnswers
    LD B,A
    NextKey:
    LD A,[DE]
    CP ASK_KEYS_END
    JR Z,NoKey
    CP B
    LD A,[HL]
    JR Z,HaveAnswer
    INC DE
    INC HL
    JR NextKey
    NoKey:
    XOR A

    ; 0 is an error, 1 is to try again, and 2 to ignore it.
    HaveAnswer:
    SUB 1
    CCF
    POP BC
    LD A,B
    RET
.endproc

;; Goes to <AskRoutine>.
;; In: AF, BC, DE, HL = what it takes
.proc CallAskRoutine
    PUSH HL
    LD HL,[AskRoutine]
    EX [SP],HL
    RET
.endproc

;; Writes the text that asks for another disk to <AskText>.
;; In: C = the drive's letter
;; Out: HL = the text
.proc MakeDiskText
    LD A,DosText::PUT_DISK
.endproc

;; Writes one of the texts of <DosTexts> to <AskText>.
;; In: A = its number, C = the drive's letter, D = the track, E = the sector
;; Out: HL = the text
.proc MakeText
    LD IX,AskText
    PUSH IX
    CALL AddText
    LD [IX],TEXT_END
    POP HL
    RET
.endproc

;; Writes one of the texts of <DosTexts>, with those that are in it.
;; In: A = its number, C = the drive's letter, D = the track, E = the sector, IX = the place
;; Out: IX = the place after it
.proc AddText
    AND ~TEXT_NUMBER & $FF
    LD HL,DosTexts
    LD B,A
    INC B
    JR TestNumber
    SkipText:
    LD A,[HL]
    INC HL
    INC A
    JR NZ,SkipText
    TestNumber:
    DJNZ SkipText
    NextCharacter:
    LD A,[HL]
    INC HL
    CP TEXT_END
    RET Z
    PUSH HL
    CALL AddTextCode
    POP HL
    JR NextCharacter
.endproc

;; Writes a character of a text, or what it stands for.
;; In: A = the character, C = the drive's letter, D = the track, E = the sector, IX = the place
;; Out: IX = the place after it
.proc AddTextCode
    OR A
    JP P,AddCharacter
    CP TEXT_DRIVE
    JR Z,AddDriveLetter
    CP TEXT_TRACK
    JR Z,Track
    CP TEXT_SECTOR
    JR NZ,AddText
    LD A,E
    JR Number
    Track:
    LD A,D
    Number:
    PUSH DE
    PUSH BC

    ; A number, without zeros before it.
    LD L,A
    LD H,0
    LD D,H                              ; D = 0, or '0' after the first digit
    LD BC,-100 & $FFFF
    CALL AddDigit
    LD BC,-10 & $FFFF
    CALL AddDigit
    LD A,L
    ADD A,'0'
    POP BC
    POP DE
    JR AddCharacter
.endproc

;; Writes a digit of a number, but no zeros before it.
;; In: HL = the number, BC = the digit's weight, negative, D = 0 if there was no digit yet, or else '0'
;; Out: HL = the rest, D = the same for the next digit
.proc AddDigit
    LD A,$FF
    Subtract:
    PUSH HL
    INC A
    ADD HL,BC
    JR NC,HaveDigit
    EX [SP],HL
    POP HL
    JR Subtract
    HaveDigit:
    POP HL
    OR A
    JR Z,Test
    LD D,'0'
    Test:
    ADD A,D
    RET Z                               ; a zero before the number
    JR AddCharacter
.endproc

;; Writes the drive's letter.
;; In: C = the letter, IX = the place
;; Out: IX = the place after it
.proc AddDriveLetter
    LD A,C
.endproc

;; Writes a character.
;; In: A = the character, IX = the place
;; Out: IX = the place after it
;; Keeps: AF, BC, DE, HL
.proc AddCharacter
    LD [IX],A
    INC IX
    RET
.endproc

;; The texts: one for each error up to 9, the one that asks for another disk, and then those of <DosText> that are parts
;; of others. <TEXT_NUMBER> marks the number of a text that is put in.
DosTexts:
    .byte TEXT_NUMBER|DosText::DRIVE,"not ready",TEXT_NUMBER|DosText::QUESTION,TEXT_END
    .byte TEXT_NUMBER|DosText::DISK,"write protected",TEXT_NUMBER|DosText::QUESTION,TEXT_END
    .byte TEXT_NUMBER|DosText::TRACK,"seek fail",TEXT_NUMBER|DosText::QUESTION,TEXT_END
    .byte TEXT_NUMBER|DosText::SECTOR,"data error",TEXT_NUMBER|DosText::QUESTION,TEXT_END
    .byte TEXT_NUMBER|DosText::SECTOR,"no data",TEXT_NUMBER|DosText::QUESTION,TEXT_END
    .byte TEXT_NUMBER|DosText::SECTOR,"missing address mark",TEXT_NUMBER|DosText::QUESTION,TEXT_END
    .byte TEXT_NUMBER|DosText::DRIVE,"bad format",TEXT_NUMBER|DosText::QUESTION,TEXT_END
    .byte TEXT_NUMBER|DosText::SECTOR,"unknown error",TEXT_NUMBER|DosText::QUESTION,TEXT_END
    .byte TEXT_NUMBER|DosText::DISK,"changed, please replace",TEXT_NUMBER|DosText::QUESTION,TEXT_END
    .byte TEXT_NUMBER|DosText::DISK,"unsuitable",TEXT_NUMBER|DosText::QUESTION,TEXT_END
    .byte "Please put the disk for ",TEXT_DRIVE,": into the drive then press any key",TEXT_END
    .byte "Drive ",TEXT_DRIVE,": ",TEXT_END
    .byte TEXT_NUMBER|DosText::DRIVE,"disk ",TEXT_END
    .byte TEXT_NUMBER|DosText::DRIVE,"track ",TEXT_TRACK,", ",TEXT_END
    .byte TEXT_NUMBER|DosText::TRACK,"sector ",TEXT_SECTOR,", ",TEXT_END
    .byte " - Retry, Ignore or Cancel? ",TEXT_END

;; The keys for <AskKeys>.
AskKeyTable:
    .byte "rRiIcC",ASK_KEYS_END

;; What each of them means: 1 to try again, 2 to ignore the error, 0 to stop.
AskAnswers:
    .byte 1,1,2,2,0,0
