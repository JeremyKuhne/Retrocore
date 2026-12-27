; retrocore: style=strict

;; Cartridges' own statements and devices: finding the cartridge that knows a name, and calling it.

;; `_`, a short form of CALL.
.proc ShortCallStatement
    RST $10                             ; GetNextCharacter
.endproc

;; The CALL statement: has a cartridge run a statement of its own.
;;
;; The name goes to <StatementName>, without the spaces after it, and each cartridge that <SlotAttributes> says has
;; statements is called at its STATEMENT routine, until one knows the name.
;;
;; In: HL = the text of the name
;; Out: HL = the text after the statement
;; Errors: Syntax error if no cartridge knows the name
;;
;; A cartridge's routine takes the text after the name in HL, and returns with carry set if it doesn't know the name.
.proc CallStatement
    LD DE,StatementName
    LD B,15
    NextCharacter:
    LD A,[HL]
    AND A
    JR Z,EndName
    CP ':'
    JR Z,EndName
    CP '('
    JR Z,EndName
    LD [DE],A
    INC DE
    INC HL
    DJNZ NextCharacter
    EndName:
    LD A,B
    CP 15
    JR Z,NotFound
    TrimSpace:
    XOR A
    LD [DE],A
    DEC DE
    LD A,[DE]
    CP ' '
    JR Z,TrimSpace

    ; Look through the four pages of each of the 16 slots, the first slot first.
    LD B,64
    LD DE,SlotAttributes
    NextPage:
    LD A,[DE]
    AND SLOT_HAS_STATEMENTS
    JR NZ,Call
    NotIt:
    INC DE
    DJNZ NextPage
    NotFound:
    JP SyntaxError
    Call:
    PUSH BC
    PUSH DE
    PUSH HL
    CALL GetPageSlot
    PUSH AF
    LD C,A
    LD L,4                              ; the STATEMENT word of the cartridge's header
    CALL ReadSlotWord
    PUSH DE
    POP IX
    POP IY
    POP HL
    DEC HL
    RST $10                             ; GetNextCharacter
    .if MODEL < MODEL_FSA1ST
    CALL Bios::CallSlot
    .else
    CALL CallStatementRoutine
    .endif
    POP DE
    POP BC
    JR C,NotIt
    RET
.endproc

;; Finds the cartridge that has a device, for <ParseDeviceName>.
;;
;; The name goes to <StatementName>, and each cartridge that <SlotAttributes> says has devices is asked at its DEVICE
;; routine, with A = $FF, until one knows the name and gives the number of the device, 0 to 3.
;;
;; In: B = the characters in the name, on the stack, from the top = the name and HL and DE to
;;   restore
;; Out: A = the device's code: 4 times its page's place in <SlotAttributes>, plus its number
;; Errors: Bad file name
.proc FindExpansionDevice
    POP HL
    LD A,B
    CP 16
    JR C,CopyName
    LD B,15
    CopyName:
    CALL GetDeviceNameStart
    NextCharacter:
    CALL ReadUppercase
    LD [DE],A
    INC HL
    INC DE
    DJNZ NextCharacter
    XOR A
    LD [DE],A
    LD B,64
    LD DE,SlotAttributes
    NextPage:
    LD A,[DE]
    AND SLOT_HAS_DEVICES
    JR NZ,Ask
    NotIt:
    INC DE
    DJNZ NextPage
    NotFound:
    JP BadFileNameError
    Ask:
    PUSH BC
    PUSH DE
    CALL GetPageSlot
    PUSH AF
    LD C,A
    LD L,6                              ; the DEVICE word of the cartridge's header
    CALL ReadSlotWord
    PUSH DE
    POP IX
    POP IY
    LD A,$FF
    CALL Bios::CallSlot
    POP DE
    POP BC
    JR C,NotIt

    ; The code: 4 * (64 - B) + the number. The codes of the built-in devices are left out.
    LD C,A
    LD A,64
    SUB B
    ADD A,A
    ADD A,A
    OR C
    CP 9
    JR C,NotFound
    CP DEVICE_GRAPHICS
    JR NC,NotFound
    POP HL
    POP DE
    AND A
    RET
.endproc

;; Calls a cartridge's DEVICE routine to do something with one of its devices.
;;
;; The stack has AF, DE and HL for the cartridge's routine, and under them the return address; the routine gets BC as
;; it is here. What that gives comes back unchanged.
;;
;; In: A = the device's code, from <FindExpansionDevice>
.proc CallExpansionDevice
    PUSH BC
    PUSH AF
    RRA
    RRA
    AND $3F
    CALL GetPageSlot::FromPlace
    PUSH AF
    LD C,A
    LD L,6                              ; the DEVICE word
    CALL ReadSlotWord
    PUSH DE
    POP IX
    POP IY
    POP AF
    AND $03
    LD [DeviceId],A
    POP BC
    POP AF
    POP DE
    POP HL
    JP Bios::CallSlot
.endproc
