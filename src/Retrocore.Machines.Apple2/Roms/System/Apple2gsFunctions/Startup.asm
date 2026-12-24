; retrocore: style=strict
;; What the screen shows as the machine starts, the firmware's vectors, and the names of the people who made the
;; machine.

.if ROM_VERSION = 0
;; The copyright notice, which nothing prints, and the initials of the firmware's author.
CopyrightNotice:
    .byte "Copyright 1977-1986 by Apple Computer, Inc. All Rights Reserved FAB"
.else
;; The messages that <ShowCopyright> prints, as <PrintMessage> takes them, in the order of their numbers.
;;
;; A message starts with a byte below $20 and ends with a 0, or it is plain ASCII up to a last character with bit 7 set.
;; A byte from 1 to $1F is a count for the character after it.
.scope StartupMessages

;; The machine's name (message <MESSAGE_STARTUP>).
MachineName:
    .byte 15, ' ', "Apple IIgs", 0

;; Apple's copyright notice.
AppleCopyright:
.if ROM_VERSION = 3
    PlainText "Copyright Apple Computer, Inc. 1977-1989"
.else
    PlainText "Copyright Apple Computer, Inc. 1977-1987"
.endif

;; A message with nothing in it.
Empty1:
    .byte 0, 0

;; The name of the firmware's author, which nothing prints.
Author:
    .byte "Fern Bachman Jr."

;; Another message with nothing in it.
Empty2:
    .byte 0, 0

;; AppleSoft's copyright, which nothing prints.
MicrosoftCopyright:
    .byte "1977 Microsoft"

;; The copyright notice's end.
AllRights:
    .byte 10, ' ', "All Rights Reserved.", 0

;; What comes before the ROM's version.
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
.if ROM_VERSION = 3
    jsr PrintBlank
.endif
    lda VersionByte
.if ROM_VERSION = 3
    jmp CallHexDigit
.else
    jmp CallHexByte
.endif
.endproc
.if ROM_VERSION = 3

;; Puts the machine's name in the middle of the screen's top line (function $A8), for the Monitor's reset.
;; Keeps: X, Y
.proc ShowName
    phx
    ldx #NAME_SIZE

    ;; Stores a character, the last first.
    NextCharacter:
    lda FIRMWARE_BANK + StartupMessages::MachineName + 1,x
    sta SCREEN_NAME - 1,x
    dex
    bne NextCharacter
    plx
    rts
.endproc

;; The first cell of the name's characters in the screen's top line.
SCREEN_NAME = $00040F

;; The characters of the name.
NAME_SIZE = 10
.endif
.endif

; What the vectors in bank $E1 start as.
.if ROM_VERSION = 3

;; The eight jumps for the vectors from <MoveInfoVector> up: those of <MoveInfo>, <SetSystemSpeed> and
;; <ArbitrateSlots>, the serial firmware's three entries, and two that do nothing.
.proc VectorTable3
    jml FIRMWARE_BANK + MoveInfo
    jml FIRMWARE_BANK + SetSystemSpeed
    jml FIRMWARE_BANK + ArbitrateSlots
    jml FIRMWARE_BANK
    jml FIRMWARE_BANK + 3
    jml FIRMWARE_BANK + 6
    jml FIRMWARE_BANK + DefaultVector
    jml FIRMWARE_BANK + DefaultVector
.endproc
.endif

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
    jml FIRMWARE_BANK + ControlPanel
    jml FIRMWARE_BANK + ApplySettings
    jml PrintMessage8Far
    jml PrintMessage16Far
    jml CallUserCommand
    jml FIRMWARE_BANK + AlternateDisplayMode
.endproc

.if ROM_VERSION = 0
;; The names of the people who made the firmware and the tools (message $FD): in two columns, for a screen of 40.
FirmwareCredits:
    .byte 2, ' ', "Firmware", 12, ' ', " Tools", KEY_RETURN
    .byte " ", 16, MOUSETEXT_MIDLINE, 4, ' ', 16, MOUSETEXT_MIDLINE, KEY_RETURN
    .byte " Gus Andrade", 9, ' ', "Eagle Berns*", KEY_RETURN
    .byte " Michael Askins", 6, ' ', "Art Cabral", KEY_RETURN
    .byte " Fern Bachman Jr*", 4, ' ', "Cheryl Ewy", KEY_RETURN
    .byte " Peter Baum", 10, ' ', "Steven Glass", KEY_RETURN
    .byte " Ed Lai", 14, ' ', "Kenton Hanson", KEY_RETURN
    .byte " Ray Montagne", 8, ' ', "Clayton Lewis", KEY_RETURN
    .byte " Peter Richert", 7, ' ', "Bennet Marks", KEY_RETURN
    .byte " Greg Seitz", 10, ' ', "Dan Oliver", KEY_RETURN
    .byte " Rich Williams", 7, ' ', "John Worthington", 2, KEY_RETURN
    .byte 0

;; The names of the people who made the hardware and the diagnostics, and of those who ran the project (message $FE).
HardwareCredits:
    .byte 2, ' ', "Hardware", 12, ' ', " Diagnostics", KEY_RETURN
    .byte " ", 17, MOUSETEXT_MIDLINE, 4, ' ', 13, MOUSETEXT_MIDLINE, KEY_RETURN
    .byte " Gary Knutson", 9, ' ', "Randy Carr", KEY_RETURN
    .byte " John MacPhee", 9, ' ', "Karl Grabe*", KEY_RETURN
    .byte " Rob Moore", 12, ' ', "John Reynolds", KEY_RETURN
    .byte " Jay Rickard", KEY_RETURN
    .byte " Laurence Thompson", 2, KEY_RETURN
    .byte "Dan Hillman--Harvey Lehtman--Nancy Stark", KEY_RETURN
    .byte 0
.elseif ROM_VERSION = 3
;; The names of the people who made the hardware, and of those who ran the project (message $F4): in two columns, for a
;; screen of 40.
HardwareCredits:
    .byte 0
    .byte " Project Management", 2, ' ', "Hardware", KEY_RETURN
    .byte 4, ' ', "Josef Friedman", 6, ' ', "Larry Thompson", KEY_RETURN
    .byte 4, ' ', "Fern Bachman,Jr.", 4, ' ', "Dan Hillman", KEY_RETURN
    .byte 4, ' ', "Anne Bachtold", 7, ' ', "Ray Jaafari", KEY_RETURN
    .byte 4, ' ', "Jane Jacobson", 7, ' ', "Gary Knutson", KEY_RETURN
    .byte 4, ' ', "Harvey Lehtman", 6, ' ', "John MacPhee", KEY_RETURN
    .byte 4, ' ', "D. Dresbach", 9, ' ', "Rob Moore", KEY_RETURN
    .byte 4, ' ', "L. Kurihara", 9, ' ', "Jay Rickard", KEY_RETURN
    .byte 24, ' ', "Todd Rudin"
    .byte 0

;; The names of the people who made the firmware, the tools and the diagnostics (message $F3): in three columns.
Credits:
    .byte 0
    .byte "Firmware", 8, ' ', "Tools", 8, ' ', "Diagnostics Michael Askins", 2, ' ', "Steven Glass", 1, ' '
    .byte "B.S. Soh", KEY_RETURN
    .byte " Gus Andrade", 5, ' ', "Eagle Berns", 2, ' ', "Randy Carr John Arkley", 5, ' ', "Art Cabral", 3, ' '
    .byte "Karl Grabe C.K. Bo (Joe)", 3, ' ', "Matt Denman", 2, ' ', "J Reynolds Peter Baum", 6, ' '
    .byte "Sue Dumont", KEY_RETURN
    .byte " Rob Turner   ", 3, ' ', "Cheryl Ewy", KEY_RETURN
    .byte " Laura Drittler", 2, ' ', "Dave Good", KEY_RETURN
    .byte " Tim Harrington", 2, ' ', "Kenton Hanson", KEY_RETURN
    .byte " Ed Lai", 10, ' ', "Suki Lee", KEY_RETURN
    .byte " Ray Montagne", 4, ' ', "Clayton Lewis", KEY_RETURN
    .byte " Peter Richert", 3, ' ', "Bennet Marks", KEY_RETURN
    .byte " Greg Seitz", 6, ' ', "Andy Stadler  ", KEY_RETURN
    .byte " Rich Williams", 3, ' ', "Mensch", KEY_RETURN
    .byte 17, ' ', "Dan Oliver", KEY_RETURN
    .byte 17, ' ', "Konstantin Othmer", KEY_RETURN
    .byte 17, ' ', "Owen Rubin", KEY_RETURN
    .byte 17, ' ', "Harry Yee"
    .byte 0
.else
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
.endif
