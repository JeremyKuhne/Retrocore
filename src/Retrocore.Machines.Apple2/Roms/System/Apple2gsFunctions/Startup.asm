; retrocore: style=strict
;; What the screen shows as the machine starts, the firmware's vectors, and the names of the people who made the
;; machine.

;; A message in plain ASCII, with bit 7 set in its last character.
;; Parameters: text = the message
.macro PlainText text
    .repeat .strlen(text), index
        .byte .strat(text, index) & $7F | (index = .strlen(text) - 1) << 7
    .endrepeat
.endmacro

;; The messages that <ShowCopyright> prints, as <PrintMessage> takes them.
;;
;; A message starts with a byte below $20 and ends with a 0, or it is plain ASCII up to a last character with bit 7 set.
;; A byte from 1 to $1F is a count for the character after it.
.scope StartupMessages

;; The machine's name (message $FF).
MachineName:
    .byte 15, ' ', "Apple IIgs", 0

;; Apple's copyright notice (message $100).
AppleCopyright:
    PlainText "Copyright Apple Computer, Inc. 1977-1987"

;; A message with nothing in it (message $101).
Empty1:
    .byte 0, 0

;; The name of the firmware's author, which nothing prints.
Author:
    .byte "Fern Bachman Jr."

;; Another message with nothing in it (message $102).
Empty2:
    .byte 0, 0

;; AppleSoft's copyright, which nothing prints.
MicrosoftCopyright:
    .byte "1977 Microsoft"

;; The copyright notice's end (message $103).
AllRights:
    .byte 10, ' ', "All Rights Reserved.", 0

;; What comes before the ROM's version (message $104).
RomVersion:
    .byte 13, ' ', "ROM Version ", 0

.endscope

;; The line of the screen for each message, from <MESSAGE_STARTUP> up.
CopyrightLines:
    .byte 0, 19, 0, 0, 21, 23

;; Shows the machine's name, the copyright notices and the ROM's version (function $A4).
.proc ShowCopyright
    jsr InitVectors
    ldx #0

    ;; Prints a message on its line.
    NextMessage:
    rep #%00100000
    .a16
    clc
    phb
    phk
    plb
    ldy a:CopyrightLines,x
    plb
    txa
    adc #MESSAGE_STARTUP
    phx
    pha
    sep #%00110000
    .a8
    jsr MoveToLine
    rep #%00110000
    pla
    jsr PrintMessage::Message16
    plx
    inx
    cpx #MESSAGE_ROM_VERSION - MESSAGE_STARTUP + 1
    bcc NextMessage
    sep #%00110000
    lda VersionByte
    jmp CallHexByte
.endproc

; What the vectors in bank $E1 start as.

;; The four jumps for the vectors from <InterruptVectors> up: the interrupt manager's, COP's, ABORT's and the system
;; failure's.
.proc VectorTable1
    jml FIRMWARE_BANK + HandleInterrupt
    jml FIRMWARE_BANK + BreakLike
    jml FIRMWARE_BANK + BreakLike
    jml FIRMWARE_BANK + ShowFatalError
.endproc

;; The ten jumps for the vectors from <FirmwareVectors> up, right after the four of <VectorTable1>.
;;
;; They write and read the battery-powered memory, set and read the time, show the Control Panel, apply the settings,
;; print a message for an 8-bit and a 16-bit A, run the user's Control-Y routine, and show the Alternate
;; Display Mode accessory.
.proc VectorTable2
    jml FIRMWARE_BANK + WriteSettings
    jml FIRMWARE_BANK + ReadSettings
    jml FIRMWARE_BANK + WriteTime
    jml FIRMWARE_BANK + ReadTime
    jml ControlPanel
    jml FIRMWARE_BANK + ApplySettings
    jml PrintMessage8Far
    jml PrintMessage16Far
    jml CallUserCommand
    jml AlternateDisplayMode
.endproc

;; The names of the people who made the machine (message $FE): in three columns, for a screen of 40.
Credits:
    .byte 0
    .byte "Firmware", 7, ' ', "Tools", 9, ' ', "Hardware", KEY_RETURN
    .byte " G Andrade", 6, ' ', "E Berns", 7, ' ', "G Knutson", KEY_RETURN
    .byte " M Askins", 7, ' ', "A Cabral", 6, ' ', "R Kurihara"
    .byte " F Bachman Jr*", 2, ' ', "C Ewy", 9, ' ', "J MacPhee", KEY_RETURN
    .byte " P Baum", 9, ' ', "S Glass*", 6, ' ', "R Moore*", KEY_RETURN
    .byte " R Doucette", 5, ' ', "K Hanson", 6, ' ', "J Rickard", KEY_RETURN
    .byte " E Lai", 10, ' ', "C Lewis", 7, ' ', "T Rudin", KEY_RETURN
    .byte " R Montagne", 5, ' ', "B Marks", 7, ' ', "L Thompson"
    .byte " P Reichert", 5, ' ', "D Oliver", 5, ' ', "Diags", KEY_RETURN
    .byte " G Seitz", 8, ' ', "J Worthington", 1, ' ', "R Carr", KEY_RETURN
    .byte " R Williams", 19, ' ', "K Grabe", KEY_RETURN
    .byte " ", 29, ' ', "J Reynolds"
    .byte "D Hillman--H Lehtman--J Medica--N Stark"
    .byte 0
    ; Unused.
    .res 3, $00
