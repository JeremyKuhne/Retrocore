; retrocore: style=strict

;; The keyboard pack: the keys that are down, the buffer of keys that have been pressed, their characters and the
;; strings that some of them stand for, repeating, and the break event.
;;
;; A key's number is 8 times its row plus its bit. The keyboard's interrupt, 50 times a second, notes the keys that were
;; pressed in the buffer. <Keyboard::ReadKey> turns one into a character, and <Keyboard::ReadCharacter> also gives the
;; strings.
;;
;; Characters from <FIRST_TOKEN> to <LAST_TOKEN> are tokens: each stands for a string that a program can change.

.scope Keyboard continued

.if MODEL = 464

;; Sets the keyboard up: the characters of the keys, their repeating, the strings, and no key pressed.
;; Keeps: IX, IY
;; Also: KM_INITIALISE (SOFT968)
.proc Initialize
    LD HL,30<<8|2                       ; six tenths of a second before a key repeats, and then 25 times a second
    CALL SetDelay
    XOR A
    LD [RepeatKey+1],A
    LD H,A                              ; the locks are off
    LD L,A
    LD [ShiftLock],HL
    LD HL,RepeatingKeys
    LD DE,-KEYS & $FFFF
    LD [RepeatTable],HL
    ADD HL,DE
    LD [ControlTable],HL
    ADD HL,DE
    LD [ShiftedTable],HL
    ADD HL,DE
    LD [NormalTable],HL
    EX DE,HL
    LD HL,FirstKeys
    LD BC,FIRST_KEYS_SIZE
    LDIR
    LD B,KEY_ROWS
    LD HL,KeyRows
    NextRow:
    LD [HL],0
    INC HL
    DJNZ NextRow
    LD B,KEY_ROWS
    NextRowRead:
    LD [HL],$FF
    INC HL
    DJNZ NextRowRead
    ; Falls into Reset.
.endproc

.else

;; Sets the keyboard up: the characters of the keys, their repeating, the strings, and no key pressed.
;; Keeps: IX, IY
;; Also: KM_INITIALISE (SOFT968)
.proc Initialize
    LD HL,30<<8|2                       ; six tenths of a second before a key repeats, and then 25 times a second
    CALL SetDelay
    XOR A
    LD [RepeatKey+1],A
    LD H,A                              ; the locks are off
    LD L,A
    LD [ShiftLock],HL

    ; The tables of 80 keys, below each other: the repeating keys', the control, the shifted and the normal
    ; characters'.
    LD BC,-KEYS & $FFFF
    LD DE,RepeatingKeys+KEYS
    LD HL,RepeatTable+1
    LD A,4                              ; as many tables
    NextTable:
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    LD [HL],D
    DEC HL
    LD [HL],E
    DEC HL
    DEC A
    JR NZ,NextTable
    LD HL,FirstKeys
    LD BC,FIRST_KEYS_SIZE
    LDIR
    LD B,KEY_ROWS
    LD DE,KeyRows
    LD HL,RowsRead
    XOR A
    NextRow:
    LD [DE],A
    INC DE
    LD [HL],$FF
    INC HL
    DJNZ NextRow
    ; Falls into Reset.
.endproc

.endif

;; Empties the buffer of keys, sets the strings and the indirections to their start, and disables the break event.
;; Keeps: IX, IY
;; Also: KM_RESET (SOFT968)
.proc Reset
    CALL ResetBuffer
    CALL DropReturned
    LD DE,ExpansionBuffer
    LD HL,EXPANSION_BUFFER_SIZE
    CALL SetUpExpansion
    LD HL,KeyboardJumps
    CALL Machine::CopyJumps
.if MODEL != 464
    CALL Machine::CopyJumps             ; the second indirection, whose data follows
.endif
    JP DisarmBreak
.endproc

;; The keyboard pack's indirections, for <Machine::CopyJumps>.
KeyboardJumps:
    .byte 3
    .word TestBreakJump
    JP TestBreak
.if MODEL != 464
    .byte 3
    .word ScanKeysJump
    JP ScanKeys
.endif

;; Waits for the next character from the keyboard, or from the string of a key that was pressed.
;; Out: A = the character; carry = set
;; Keeps: BC, DE, HL, IX, IY
;; Also: KM_WAIT_CHAR (SOFT968)
.proc WaitCharacter
    CALL ReadCharacter
    JR NC,WaitCharacter
    RET
.endproc

;; Gets the next character from the keyboard, or from the string of a key that was pressed, if there is one.
;; Out: carry = set if there is one, and A = the character
;; Keeps: BC, DE, HL, IX, IY
;; Also: KM_READ_CHAR (SOFT968)
.proc ReadCharacter
    PUSH HL
    LD HL,ReturnedCharacter
    LD A,[HL]
    LD [HL],NO_CHARACTER
    CP [HL]
    JR C,Done                           ; one was put back
    LD HL,[ExpansionPosition]
    LD A,H
    OR A
    JR NZ,FromString                    ; a string goes on
    NextKey:
    CALL ReadKey
    JR NC,Done
    CP FIRST_TOKEN
    JR C,Done
    CP LAST_TOKEN+1
    CCF
    JR C,Done
    LD H,A
    LD L,0
    FromString:
    PUSH DE
    CALL GetExpansion
    JR C,Store
    LD H,0                              ; the string is at its end
    Store:
    INC L
    LD [ExpansionPosition],HL
    POP DE
    JR NC,NextKey
    Done:
    POP HL
    RET
.endproc

;; Forgets the character that was put back.
;; Keeps: F, BC, DE, HL, IX, IY
.proc DropReturned
    LD A,NO_CHARACTER
    ; Falls into ReturnCharacter.
.endproc

;; Puts a character back, for <ReadCharacter> to give it again.
;; In: A = the character, or <NO_CHARACTER> for none
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: KM_CHAR_RETURN (SOFT968)
.proc ReturnCharacter
    LD [ReturnedCharacter],A
    RET
.endproc

.if MODEL != 464

;; Reads all characters that there are, and forgets them.
;; Keeps: BC, DE, HL, IX, IY
;; Also: KM_FLUSH (SOFT968)
.proc Flush
    CALL ReadCharacter
    JR C,Flush
    RET
.endproc

.endif

;; Gives the strings a new place, and sets them to their start.
;; In: DE = the address; HL = the size, at least 49 bytes
;; Out: carry = set if the size is enough
;; Keeps: IX, IY
;; Also: KM_EXP_BUFFER (SOFT968)
.proc SetExpansionBuffer
    CALL SetUpExpansion
    CCF
    EI
    RET
.endproc

;; Does <SetExpansionBuffer>, but with the interrupts off after.
;; In: DE = the address; HL = the size
;; Out: carry = clear if the size is enough
;; Keeps: IX, IY
.proc SetUpExpansion
    DI
    LD A,L
    SUB <FIRST_STRINGS_SIZE
    LD A,H
    SBC A,>FIRST_STRINGS_SIZE
    RET C
    ADD HL,DE
    LD [ExpansionLimit],HL
    EX DE,HL
    LD [ExpansionStart],HL
    LD BC,10<<8|'0'                     ; the digits' keys
    NextDigit:
    LD [HL],1
    INC HL
    LD [HL],C
    INC HL
    INC C
    DJNZ NextDigit
    EX DE,HL
    LD HL,FirstStrings
    LD C,10
    LDIR
    EX DE,HL
    LD B,FIRST_TOKENS_EMPTY             ; the other tokens have empty strings
    XOR A
    NextEmpty:
    LD [HL],A
    INC HL
    DJNZ NextEmpty
    LD [ExpansionEnd],HL
    LD [ExpansionPosition+1],A
    RET
.endproc

;; The strings of the tokens after those of the digits, each after its length.
FirstStrings:
    .byte 1, "."
    .byte 1, Ascii::CR
    .byte 5, "RUN", '"', Ascii::CR

;; Gives a token a new string.
;; In: B = the token; C = the string's length; HL = its address
;; Out: carry = set if there is such a token and space for the string
;; Keeps: B, IX, IY
;; Also: KM_SET_EXPAND (SOFT968)
.proc SetExpansion
.if MODEL = 464
    DI
    LD A,B
    CALL FindString
    JR NC,Failed
.else
    LD A,B
    CALL FindString
    RET NC
.endif
    PUSH BC
    PUSH DE
    PUSH HL
    CALL ResizeString
    CCF
    POP HL
    POP DE
    POP BC
.if MODEL = 464
    JR NC,Failed
.else
    RET NC
.endif
    DEC DE
    LD A,C                              ; the length comes first
    INC C
    Next:
    LD [DE],A
    INC DE
    RST $20
    INC HL
    DEC C
    JR NZ,Next
    LD HL,ExpansionPosition+1
    LD A,B
    XOR [HL]                            ; does a key give the characters of this token now?
    JR NZ,Done
    LD [HL],A                           ; then it stops
    Done:
    SCF
.if MODEL = 464
    Failed:
    EI
.endif
    RET
.endproc

;; Makes the space for a token's string longer or shorter.
;; In: A = the length; DE = the string's address; C = the new length
;; Out: carry = set if there is no space
;; Keeps: IX, IY
.proc ResizeString
    LD B,0
    LD H,B
    LD L,A
    LD A,C
    SUB L
    RET Z
    JR NC,Longer
    LD A,L
    LD L,C
    LD C,A
    ADD HL,DE                           ; where its end will be
    EX DE,HL
    ADD HL,BC                           ; where it was
    CALL GetSizeAfter
    JR Z,StoreEnd
    LDIR
    JR StoreEnd
    Longer:
    LD C,A
    ADD HL,DE
    PUSH HL
    LD HL,[ExpansionEnd]
    ADD HL,BC
    EX DE,HL                            ; the new end of all the strings
    LD HL,[ExpansionLimit]
    LD A,L
    SUB E
    LD A,H
    SBC A,D
    POP HL
    RET C                               ; it would be past the buffer's
    CALL GetSizeAfter
    LD HL,[ExpansionEnd]
    JR Z,StoreEnd
    PUSH DE
    DEC DE
    DEC HL
    LDDR
    POP DE
    StoreEnd:
    LD [ExpansionEnd],DE
    OR A
    RET
.endproc

;; Gets how many bytes the strings have after an address.
;; In: HL = the address
;; Out: BC = the number of bytes; zero = set for none
;; Keeps: DE, HL, IX, IY
.proc GetSizeAfter
    LD A,[ExpansionEnd]
    SUB L
    LD C,A
    LD A,[ExpansionEnd+1]
    SBC A,H
    LD B,A
    OR C
    RET
.endproc

;; Gets a character of a token's string.
;; In: A = the token; L = the character's number, from 0
;; Out: carry = set if there is such a character, and A = the character
;; Keeps: BC, HL, IX, IY
;; Also: KM_GET_EXPAND (SOFT968)
.proc GetExpansion
    CALL FindString
    RET NC
    CP L
    RET Z
    CCF
    RET NC
    PUSH HL
    LD H,0
    ADD HL,DE
    LD A,[HL]
    POP HL
    SCF
    RET
.endproc

;; Finds a token's string.
;; In: A = the token
;; Out: carry = set if there is such a token; DE = the string's address; A = its length
;; Keeps: BC, HL, IX, IY
.proc FindString
    AND $7F
    CP TOKENS
    RET NC
    PUSH HL
    LD HL,[ExpansionStart]
    LD DE,0
    INC A
    Next:
    ADD HL,DE
    LD E,[HL]                           ; the length
    INC HL
    DEC A
    JR NZ,Next
    LD A,E
    EX DE,HL
    POP HL
    SCF
    RET
.endproc

;; Waits for a key's character. A token is given as it is.
;; Out: A = the character; carry = set
;; Keeps: BC, DE, HL, IX, IY
;; Also: KM_WAIT_KEY (SOFT968)
.proc WaitKey
    CALL ReadKey
    JR NC,WaitKey
    RET
.endproc

;; Gets a key's character from the buffer, if there is one. A token is given as it is, and the codes for the locks are
;; obeyed.
;; Out: carry = set if there is one, and A = the character
;; Keeps: BC, DE, HL, IX, IY
;; Also: KM_READ_KEY (SOFT968)
.proc ReadKey
    PUSH HL
    PUSH BC
    Next:
    CALL GetKey
    JR NC,Done
    LD A,C
    CP BREAK_CHARACTER
    JR Z,Found                          ; a break event stands for itself
    AND KEY_ROW
    ADD A,A
    ADD A,A
    ADD A,A
    DEC A                               ; the number of the row's first key, less 1
    NextBit:
    INC A
    RRC B
    JR NC,NextBit
    CALL TranslateKey
    LD HL,CapsLock
    BIT 7,[HL]
    JR Z,TestCodes
    CP 'a'
    JR C,TestCodes
    CP 'z'+1
    JR NC,TestCodes
    ADD A,<('A'-'a')
    TestCodes:
    CP IGNORED_KEY
    JR Z,Next
    CP SHIFT_LOCK_KEY
    LD HL,ShiftLock
    JR Z,TurnLock
    CP CAPS_LOCK_KEY
    INC HL
    JR NZ,Found
    TurnLock:
    LD A,[HL]
    CPL
    LD [HL],A
    JR Next
    Found:
    SCF
    Done:
    POP BC
    POP HL
    RET
.endproc

;; Gets a key's character, by the shift and control keys and the shift lock.
;; In: A = the key; C = <CONTROL_DOWN> and <SHIFT_DOWN>
;; Out: A = the character
;; Keeps: DE, IX, IY
.proc TranslateKey
    RL C                                ; the control key's bit
    JP C,GetControlKey
    LD B,A
    LD A,[ShiftLock]
    OR C
    AND SHIFT_DOWN<<1
    LD A,B
    JP NZ,GetShiftedKey
    JP GetNormalKey
.endproc

;; Gets the state of the locks.
;; Out: L = the shift lock; H = the caps lock, each $FF for on and 0 for off
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KM_GET_STATE (SOFT968)
.proc GetLocks
    LD HL,[ShiftLock]
    RET
.endproc

.if MODEL != 464

;; Sets the locks.
;; In: L = the shift lock; H = the caps lock, each $FF for on and 0 for off
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: KM_SET_LOCKS (SOFT968)
.proc SetLocks
    LD [ShiftLock],HL
    RET
.endproc

.endif

;; Reads the keyboard, puts the keys that have been pressed into the buffer, repeats the last one, and tests for a
;; break. On the 664 and the 6128 this is what `ScanKeysJump` has at the start.
;; Keeps: IX, IY
.proc ScanKeys
    LD DE,RowsNow
    LD HL,RowsRead
    CALL Machine::ScanKeyboard
    LD A,[RowsNow+SHIFT_ROW]
    AND SHIFT_DOWN|CONTROL_DOWN
    LD C,A
    LD HL,KeyRows+SHIFT_ROW
    OR [HL]
    LD [HL],A
    LD HL,RowsNow
    LD DE,KeyRows
    LD B,0
    NextRow:
    LD A,[DE]
    XOR [HL]
    AND [HL]                            ; the keys that weren't down before
    CALL NZ,AddKeys
    LD A,[HL]
    LD [DE],A
    INC HL
    INC DE
    INC C
    LD A,C
    AND KEY_ROW
    CP KEY_ROWS
    JR NZ,NextRow
    LD A,C
    AND SHIFT_DOWN|CONTROL_DOWN
    BIT MAY_BREAK,C
    LD C,A
    CALL NZ,TestBreakJump
    LD A,B
    OR A
    RET NZ                              ; there was a new key: nothing repeats

    ; The last key repeats if its time is up, it is still down and the buffer is empty.
    LD HL,RepeatCount
    DEC [HL]
    RET NZ
    LD HL,[RepeatKey]
    EX DE,HL
    LD B,D
    LD D,0
    LD HL,KeyRows
    ADD HL,DE
    LD A,[HL]
    LD HL,[RepeatTable]
    ADD HL,DE
    AND [HL]
    AND B
    RET Z                               ; it isn't down, or it doesn't repeat
    LD HL,RepeatCount
    INC [HL]                            ; not now, but at the next scan
    LD A,[KeysWaiting]
    OR A
    RET NZ
    LD A,C
    OR E
    LD C,A
    LD A,[RepeatSpeed]
    ; Falls into AddKey.
.endproc

;; Puts a key into the buffer, to be the one that repeats.
;; In: A = the scans until it repeats; B = the bit in its row; C = its row, with <SHIFT_DOWN> and <CONTROL_DOWN>
;; Out: C = the same, with <MAY_BREAK> for a key in the escape key's row, other than TAB
;; Keeps: B, DE, IX, IY
.proc AddKey
    LD [RepeatCount],A
    CALL PutKey
    LD A,C
    AND KEY_ROW
    LD L,A
    LD H,B
    LD [RepeatKey],HL
    CP ESCAPE_ROW
    RET NZ
    BIT TAB_BIT,B
    RET NZ
    SET MAY_BREAK,C
    RET
.endproc

;; Kicks the break event if the escape key is down, and restarts the computer if only it and the shift and control keys
;; are. This is what <TestBreakJump> has at the start.
;; In: C = <SHIFT_DOWN> and <CONTROL_DOWN> for the keys that are down
;; Keeps: BC, DE, IX, IY
.proc TestBreak
    LD HL,KeyRows+ESCAPE_ROW
    BIT ESCAPE_BIT,[HL]
    RET Z
    LD A,C
    XOR SHIFT_DOWN|CONTROL_DOWN
    JR NZ,KickBreak
    PUSH BC
    INC HL

    ; The sum of all rows tells if another key is down.
    LD B,KEY_ROWS
    NextRow:
    ADC A,[HL]
    DEC HL
    DJNZ NextRow
    POP BC
    CP SHIFT_DOWN|CONTROL_DOWN|1<<ESCAPE_BIT
    JR NZ,KickBreak
    RST $00
    ; Falls into AddKeys.
.endproc

;; Puts the new keys of a row into the buffer.
;; In: A = their bits, at least one; C = the row, with <SHIFT_DOWN> and <CONTROL_DOWN>
;; Out: B = the bit of the last one; C = as after <AddKey>
;; Keeps: DE, HL, IX, IY
.proc AddKeys
    PUSH HL
    PUSH DE
    Next:
    LD E,A
    CPL
    INC A
    AND E                               ; only the lowest bit
    LD B,A
    LD A,[RepeatDelay]
    CALL AddKey
    LD A,B
    XOR E                               ; without it
    JR NZ,Next
    POP DE
    POP HL
    RET
.endproc

;; Gets the state of the joysticks.
;; Out: H, A = joystick 0; L = joystick 1, with bits 0 to 6 for up, down, left, right, fire 2, fire 1 and a spare
;;   button
;; Keeps: BC, DE, IX, IY
;; Also: KM_GET_JOYSTICK (SOFT968)
.proc GetJoysticks
    LD A,[KeyRows+JOYSTICK_1_ROW]
    AND JOYSTICK_BITS
    LD L,A
    LD A,[KeyRows+JOYSTICK_0_ROW]
    AND JOYSTICK_BITS
    LD H,A
    RET
.endproc

;; Gets the times for repeating keys.
;; Out: H = the scans before a key repeats; L = the scans between repeats
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KM_GET_DELAY (SOFT968)
.proc GetDelay
    LD HL,[RepeatSpeed]
    RET
.endproc

;; Sets the times for repeating keys.
;; In: H = the scans before a key repeats; L = the scans between repeats, both in fiftieths of a second
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: KM_SET_DELAY (SOFT968)
.proc SetDelay
    LD [RepeatSpeed],HL
    RET
.endproc

;; Enables the break event.
;; In: DE = its routine; C = the routine's ROM
;; Keeps: C, DE, IX, IY
;; Also: KM_ARM_BREAK (SOFT968)
.proc ArmBreak
    CALL DisarmBreak
    LD HL,BreakEvent
    LD B,CLASS_EXPRESS
    CALL Kernel::InitializeEvent
    LD A,$FF
    LD [BreakIsArmed],A
    RET
.endproc

;; Disables the break event.
;; Keeps: BC, DE, IX, IY
;; Also: KM_DISARM_BREAK (SOFT968)
.proc DisarmBreak
    PUSH BC
    PUSH DE
    LD HL,BreakIsArmed
    LD [HL],0
    INC HL
    CALL Kernel::DeleteSync
    POP DE
    POP BC
    RET
.endproc

;; If the break event is enabled, kicks it, disables it, and puts <BREAK_CHARACTER> into the buffer.
;; Keeps: BC, DE, IX, IY
;; Also: KM_BREAK_EVENT (SOFT968)
.proc KickBreak
    LD HL,BreakIsArmed
    LD A,[HL]
    LD [HL],0
    CP [HL]
    RET Z
    PUSH BC
    PUSH DE
    INC HL
    CALL Kernel::KickEvent
    LD C,BREAK_CHARACTER
    CALL PutKey
    POP DE
    POP BC
    RET
.endproc

;; Tells if a key repeats.
;; In: A = the key
;; Out: zero = clear if it does; carry = clear
;; Keeps: BC, DE, IX, IY
;; Also: KM_GET_REPEAT (SOFT968)
.proc GetRepeat
    LD HL,[RepeatTable]
    JR TestKey::Test
.endproc

;; Sets if a key repeats.
;; In: A = the key; B = $FF for yes and 0 for no
;; Keeps: B, DE, IX, IY
;; Also: KM_SET_REPEAT (SOFT968)
.proc SetRepeat
    CP KEYS
    RET NC
    LD HL,[RepeatTable]
    CALL FindKeyBit
.if MODEL = 464
    LD C,A                              ; the bits to keep are 1 in C
    CPL
    AND [HL]
    LD [HL],A
    LD A,C                              ; the key's bit
    AND B
    OR [HL]
.else
    CPL
    LD C,A                              ; the bits to keep are 1 in C
    LD A,[HL]
    XOR B
    AND C
    XOR B
.endif
    LD [HL],A
    RET
.endproc

;; Tells if a key is down.
;; In: A = the key
;; Out: zero = clear if it is; carry = clear; C = <SHIFT_DOWN> and <CONTROL_DOWN> for the keys that are down
;; Keeps: B, DE, IX, IY
;; Also: KM_TEST_KEY (SOFT968)
.proc TestKey
    PUSH AF
    LD A,[KeyRows+SHIFT_ROW]
    AND SHIFT_DOWN|CONTROL_DOWN
    LD C,A
    POP AF
    LD HL,KeyRows
    Test:
    CALL FindKeyBit
    AND [HL]
    RET
.endproc

;; Finds a key's bit in a table of rows.
;; In: A = the key; HL = the table
;; Out: HL = the address of its row; A = its bit's mask
;; Keeps: BC, DE, IX, IY
.proc FindKeyBit
    PUSH DE
    PUSH AF
    AND <~$07
    RRCA
    RRCA
    RRCA
    LD E,A
    LD D,0
    ADD HL,DE
    POP AF
    PUSH HL
    LD HL,BitMasks
    AND $07
    LD E,A
    ADD HL,DE
    LD A,[HL]
    POP HL
    POP DE
    RET
.endproc

;; The masks of bits 0 to 7.
BitMasks:
    .byte 1, 2, 4, 8, $10, $20, $40, $80

;; Empties the buffer of keys, and leaves the interrupts off.
;; Keeps: BC, DE, IX, IY
.proc ResetBuffer
    DI
    LD HL,FreeKeysPlus1
    LD [HL],KEY_BUFFER_ENTRIES+1
    INC HL
    XOR A
    LD [HL],A
    INC HL
    LD [HL],1
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    RET
.endproc

;; Puts a key into the buffer.
;; In: B = the bit in its row; C = its row, with <SHIFT_DOWN> and <CONTROL_DOWN>
;; Out: carry = set if there was space
;; Keeps: BC, DE, IX, IY
.proc PutKey
    LD HL,FreeKeysPlus1
    OR A
    DEC [HL]
    JR Z,Done
    CALL NextEntry
    LD [HL],C
    INC HL
    LD [HL],B
    LD HL,KeysWaiting
    INC [HL]
    LD HL,KeysPlus1
    SCF
    Done:
    INC [HL]                            ; the keys less, or the free entries more by the one that wasn't used
    RET
.endproc

;; Gets the oldest key from the buffer.
;; Out: carry = set if there is one; B = the bit in its row; C = its row, with <SHIFT_DOWN> and <CONTROL_DOWN>
;; Keeps: DE, IX, IY
.proc GetKey
    LD HL,KeysPlus1
    OR A
    DEC [HL]
    JR Z,Done
    CALL NextEntry
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD HL,KeysWaiting
    DEC [HL]
    LD HL,FreeKeysPlus1
    SCF
    Done:
    INC [HL]
    RET
.endproc

;; Goes to the buffer's next entry.
;; In: HL = the address before the entry's number
;; Out: HL = the entry's address
;; Keeps: BC, DE, IX, IY
.proc NextEntry
    INC HL
    INC [HL]
    LD A,[HL]
    CP KEY_BUFFER_ENTRIES
    JR NZ,GetAddress
    XOR A
    LD [HL],A
    GetAddress:
    ADD A,A
.if MODEL = 464
    ADC A,<KeyBuffer
    LD L,A
    ADC A,>KeyBuffer
    SUB L
    LD H,A
.else
    ADD A,<KeyBuffer
    LD L,A
    LD H,>KeyBuffer
.endif
    RET
.endproc

;; Gets a key's character without shift and control.
;; In: A = the key
;; Out: A = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_GET_TRANSLATE (SOFT968)
.proc GetNormalKey
    LD HL,[NormalTable]
    JR GetControlKey::Get
.endproc

;; Gets a key's character with shift.
;; In: A = the key
;; Out: A = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_GET_SHIFT (SOFT968)
.proc GetShiftedKey
    LD HL,[ShiftedTable]
    JR GetControlKey::Get
.endproc

;; Gets a key's character with control.
;; In: A = the key
;; Out: A = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_GET_CONTROL (SOFT968)
.proc GetControlKey
    LD HL,[ControlTable]
    Get:
    ADD A,L
    LD L,A
    ADC A,H
    SUB L
    LD H,A
    LD A,[HL]
    RET
.endproc

;; Sets a key's character without shift and control.
;; In: A = the key; B = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_SET_TRANSLATE (SOFT968)
.proc SetNormalKey
    LD HL,[NormalTable]
    JR SetControlKey::Set
.endproc

;; Sets a key's character with shift.
;; In: A = the key; B = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_SET_SHIFT (SOFT968)
.proc SetShiftedKey
    LD HL,[ShiftedTable]
    JR SetControlKey::Set
.endproc

;; Sets a key's character with control.
;; In: A = the key; B = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_SET_CONTROL (SOFT968)
.proc SetControlKey
    LD HL,[ControlTable]
    Set:
    CP KEYS
    RET NC
    ADD A,L
    LD L,A
    ADC A,H
    SUB L
    LD H,A
    LD [HL],B
    RET
.endproc

;; The characters of the 80 keys at the start, eight to a row, and which keys repeat. The rows from 0: the cursor keys,
;; the number pad, the letters and digits from right to left, and the joystick with DEL. Joystick 1 has the bits of row
;; 6 too.
FirstKeys:
    ; Without shift and control.
    .byte $F0, $F3, $F1, $89, $86, $83, $8B, $8A
    .byte $F2, $E0, $87, $88, $85, $81, $82, $80
    .byte $10, '[', $0D, ']', $84, $FF, $5C, $FF
    .byte '^', '-', '@', 'p', ';', ':', '/', '.'
    .byte '0', '9', 'o', 'i', 'l', 'k', 'm', ','
    .byte '8', '7', 'u', 'y', 'h', 'j', 'n', $20
    .byte '6', '5', 'r', 't', 'g', 'f', 'b', 'v'
    .byte '4', '3', 'e', 'w', 's', 'd', 'c', 'x'
    .byte '1', '2', $FC, 'q', 9, 'a', $FD, 'z'
    .byte $0B, $0A, 8, 9, 'X', 'Z', $FF, $7F

    ; With shift.
    .byte $F4, $F7, $F5, $89, $86, $83, $8B, $8A
    .byte $F6, $E0, $87, $88, $85, $81, $82, $80
    .byte $10, '{', $0D, '}', $84, $FF, '`', $FF
    .byte $A3, '=', '|', 'P', '+', '*', '?', '>'
    .byte '_', ')', 'O', 'I', 'L', 'K', 'M', '<'
    .byte '(', $27, 'U', 'Y', 'H', 'J', 'N', $20
    .byte '&', '%', 'R', 'T', 'G', 'F', 'B', 'V'
    .byte '$', '#', 'E', 'W', 'S', 'D', 'C', 'X'
    .byte '!', $22, $FC, 'Q', 9, 'A', $FD, 'Z'
    .byte $0B, $0A, 8, 9, 'X', 'Z', $FF, $7F

    ; With control.
    .byte $F8, $FB, $F9, $89, $86, $83, $8C, $8A
    .byte $FA, $E0, $87, $88, $85, $81, $82, $80
    .byte $10, $1B, $0D, $1D, $84, $FF, $1C, $FF
    .byte $1E, $FF, 0, $10, $FF, $FF, $FF, $FF
    .byte $1F, $FF, $0F, 9, $0C, $0B, $0D, $FF
    .byte $FF, $FF, $15, $19, 8, $0A, $0E, $FF
    .byte $FF, $FF, $12, $14, 7, 6, 2, $16
    .byte $FF, $FF, 5, $17, $13, 4, 3, $18
    .byte $FF, $7E, $FC, $11, $E1, 1, $FE, $1A
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $7F

    ; The keys that repeat, a bit for each.
    .byte %00000111, %00000011, %01001011, %11111111, %11111111
    .byte %11111111, %11111111, %11111111, %10101011, %10001111

.if MODEL = 464

    .res 5, $C7                         ; not used

.endif

.endscope
