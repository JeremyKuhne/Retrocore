; retrocore: style=strict ignore=unlinked-name:CLEAR|Menu -- keys, BASIC's commands and the menu's words
;; DELUXE RS-232 PROGRAM PAK: THE MENU'S OPTIONS AND MESSAGES, AND THE KEYBOARD
;;
;; Runs at $C028-$C3E3. Rs232Pak.asm describes the program as a whole.

;; In an option's text: a label from <Labels> follows, as its offset from there.
TEXT_LABEL = $FF

;; In an option's text, after the '=' it shows: the offset in <Work> of a field whose text follows it.
TEXT_FIELD = '='

;; What ends <Options>.
OPTIONS_END = $80

;; The offset of a label from <Labels>, as an option's text gives it.
;; Parameters: label = the label's text
.macro LabelOffset label
    .byte TEXT_LABEL, <(label - Labels)
.endmacro

;; An option's field and value: the menu shows the option's text when the field holds the value, and its key,
;; the text's first character, sets the field to the value.
;; Parameters: field = the field's offset in <Work>, value = the value
.macro Option field, value
    .byte <(field), value
.endmacro

;; The Protocol Menu's options, which <ShowMenu> shows and <CycleOption> steps through: each is a field and a value
;; (<Option>), then the text the menu shows when the field holds the value, ending with a zero. In the text, a
;; <TEXT_LABEL> byte brings in a label from <Labels>, and '=' a field's own text (<TEXT_FIELD>). The options of a
;; field follow one another in the order a key steps through them; <OPTIONS_END> ends the table.
Options:
    Option Work::BAUD_RATE, $02
    .byte "B"
    LabelOffset BaudRateLabel
    .byte "75", 0
    Option Work::BAUD_RATE, $03
    .byte "B"
    LabelOffset BaudRateLabel
    .byte "110", 0
    Option Work::BAUD_RATE, $06
    .byte "B"
    LabelOffset BaudRateLabel
    .byte "300", 0
    Option Work::BAUD_RATE, $07
    .byte "B"
    LabelOffset BaudRateLabel
    .byte "600", 0
    Option Work::BAUD_RATE, $08
    .byte "B"
    LabelOffset BaudRateLabel
    .byte "1200", 0
    Option Work::BAUD_RATE, $0A
    .byte "B"
    LabelOffset BaudRateLabel
    .byte "2400", 0
    Option Work::BAUD_RATE, $0C
    .byte "B"
    LabelOffset BaudRateLabel
    .byte "4800", 0
    Option Work::BAUD_RATE, $0E
    .byte "B"
    LabelOffset BaudRateLabel
    .byte "9600", 0
    Option Work::BAUD_RATE, $0F
    .byte "B"
    LabelOffset BaudRateLabel
    .byte "19200", 0
    Option Work::DUPLEX, $00
    .byte "D"
    LabelOffset DuplexLabel
    .byte "HALF", 0
    Option Work::DUPLEX, $FF
    .byte "D"
    LabelOffset DuplexLabel
    .byte "FULL", 0
    Option Work::WORD_LENGTH, CONTROL_SEVEN_BITS
    .byte "W"
    LabelOffset WordLengthLabel
    .byte "7 BITS", 0
    Option Work::WORD_LENGTH, $00
    .byte "W"
    LabelOffset WordLengthLabel
    .byte "8 BITS", 0
    Option Work::PARITY, $00
    .byte "P"
    LabelOffset ParityLabel
    .byte "NONE", 0
    Option Work::PARITY, $20
    .byte "P"
    LabelOffset ParityLabel
    .byte "ODD", 0
    Option Work::PARITY, $60
    .byte "P"
    LabelOffset ParityLabel
    .byte "EVEN", 0
    Option Work::PARITY, $E0
    .byte "P"
    LabelOffset ParityLabel
    .byte "IGNORED", 0
    Option Work::STOP_BITS, $00
    .byte "S"
    LabelOffset StopBitsLabel
    .byte "1", 0
    Option Work::STOP_BITS, $80
    .byte "S"
    LabelOffset StopBitsLabel
    .byte "2", 0
    Option Work::AUTO_LINE_FEED, $00
    .byte "L"
    LabelOffset AutoLineFeedLabel
    .byte "OFF", 0
    Option Work::AUTO_LINE_FEED, $FF
    .byte "L"
    LabelOffset AutoLineFeedLabel
    .byte "ON", 0
    Option Work::LOWERCASE, $FF
    .byte "U: UPPER AND LOWER CASE", 0
    Option Work::LOWERCASE, $00
    .byte "U: UPPER CASE ONLY", 0
    Option Work::MODEM, $00
    .byte "M: MODEM I", 0
    Option Work::MODEM, $01
    .byte "M: MODEM II", 0

    ; The phone number's line, while it is asked for and once it is typed.
    Option Work::PHONE_STATE, $01
    LabelOffset PhoneLabel
    .byte "?", 0
    Option Work::PHONE_STATE, $02
    LabelOffset PhoneLabel
    .byte TEXT_FIELD, Work::PHONE_NUMBER, 0

    Option Work::MODE, MODE_TERMINAL
    .byte "Z: TERMINAL COMMUNICATIONS MODE", 0
    Option Work::MODE, MODE_STORE_AND_FORWARD
    .byte "Z: STORE AND FORWARD", 0
    Option Work::MODE, MODE_TRANSMIT_BASIC
    .byte "Z: TRANSMIT"
    LabelOffset BasicProgramLabel
    .byte 0
    Option Work::MODE, MODE_RECEIVE_BASIC
    .byte "Z: RECEIVE"
    LabelOffset BasicProgramLabel
    .byte 0

    ; Machine code's modes show their addresses on the lines after, asked for and then given.
    Option Work::MODE, MODE_TRANSMIT_CODE_ASK
    .byte "Z"
    LabelOffset TransmitCodeLabel
    .byte 0
    Option Work::MODE, MODE_TRANSMIT_CODE_ASK
    LabelOffset StartingAddressLabel
    .byte "?", 0
    Option Work::MODE, MODE_TRANSMIT_CODE_ASK
    LabelOffset EndingAddressLabel
    .byte "?", 0
    Option Work::MODE, MODE_TRANSMIT_CODE
    .byte "Z"
    LabelOffset TransmitCodeLabel
    .byte 0
    Option Work::MODE, MODE_TRANSMIT_CODE
    LabelOffset StartingAddressLabel
    .byte TEXT_FIELD, Work::START_ADDRESS, 0
    Option Work::MODE, MODE_TRANSMIT_CODE
    LabelOffset EndingAddressLabel
    .byte TEXT_FIELD, Work::END_ADDRESS, 0
    Option Work::MODE, MODE_RECEIVE_CODE_ASK
    .byte "Z"
    LabelOffset ReceiveCodeLabel
    .byte 0
    Option Work::MODE, MODE_RECEIVE_CODE_ASK
    LabelOffset StartingAddressLabel
    .byte "?", 0
    Option Work::MODE, MODE_RECEIVE_CODE
    .byte "Z"
    LabelOffset ReceiveCodeLabel
    .byte 0
    Option Work::MODE, MODE_RECEIVE_CODE
    LabelOffset StartingAddressLabel
    .byte TEXT_FIELD, Work::START_ADDRESS, 0
    Option Work::MODE, MODE_BASIC
    .byte "Z: GO TO ", '"', "BASIC", '"', 0

    ; Shown after machine code whose sum is wrong.
    Option Work::CHECKSUM, $FF
    .byte " * DATA ERROR *", 0
    .byte OPTIONS_END

;; The version line, which the menu shows at its foot.
Version:
    .byte "V-1.00.00 COPR. 1983 TANDY CORP", 0

;; A line nothing shows, and with no zero after it.
AllRightsReserved:
    .byte "ALL RIGHTS RESERVED"

;; The menu's prompt, above <Version>. BREAK is in lower case, which the VDG shows inverted.
MenuPrompt:
    .byte "CHANGE ITEM OR break FROM MENU:", 0

;; The menu's title.
Title:
    .byte "DELUXE RS-232 PROGRAM PAK", Ascii::CR, 0

; The labels the options bring in, as offsets from Labels.

;; Inherit: <Labels>
BaudRateLabel:
    .byte ": BAUD RATE: ", 0

;; Inherit: <Labels>
DuplexLabel:
    .byte ": DUPLEX: ", 0

;; Inherit: <Labels>
WordLengthLabel:
    .byte ": WORD LENGTH: ", 0

;; Inherit: <Labels>
ParityLabel:
    .byte ": PARITY: ", 0

;; Inherit: <Labels>
StopBitsLabel:
    .byte ": STOP BITS: ", 0

;; Inherit: <Labels>
AutoLineFeedLabel:
    .byte ": AUTO LINE FEED: ", 0

;; Inherit: <Labels>
PhoneLabel:
    .byte "   PHONE #", 0

;; Inherit: <Labels>
EndingAddressLabel:
    .byte "          ENDING ADDRESS", 0

;; Inherit: <Labels>
BasicProgramLabel:
    .byte " BASIC PROGRAM", 0

;; Inherit: <Labels>
ReceiveCodeLabel:
    .byte ": RECEIVE MACHINE CODE", 0

;; Inherit: <Labels>
StartingAddressLabel:
    .byte "        STARTING ADDRESS", 0

;; Inherit: <Labels>
TransmitCodeLabel:
    .byte ": TRANSMIT MACHINE CODE", 0

;; Where the offsets an option's text gives for a label count from: <BasicProgramLabel>'s second character, so that
;; every label is within a signed byte of it.
Labels = BasicProgramLabel+1

;; What the terminal answers ESC I with: VIDTEX's identification of a terminal, then a carriage return.
TerminalId:
    .byte "#RS5", Ascii::CR, 0

;; One key's codes: alone, with SHIFT, and with the down arrow, the terminal's control key.
;; Parameters: plain = the code alone, shifted = with SHIFT, control = with the down arrow
.macro Key plain, shifted, control
    .byte plain, shifted, control
.endmacro

;; What each key sends, three bytes a key: alone, with SHIFT, and with the down arrow (<Key>). The keys are in
;; <ReadKey>'s order, the row times eight plus the column: @ and the letters, the arrows and the space bar, the digits
;; and the punctuation, then ENTER, CLEAR and BREAK. Codes from $F5 up are the terminal's own (the KEY_ codes), and
;; <KEY_NONE> is no character.
KeyTable:
    Key '@', KEY_NONE, Ascii::ESC
    .repeat 26, letter
    Key 'a'+letter, 'A'+letter, 1+letter
    .endrepeat
    Key Ascii::SUB, Ascii::SUB, KEY_NONE                ; the up arrow
    Key Ascii::LF, Ascii::LF, KEY_NONE                  ; the down arrow
    Key Ascii::BS, Ascii::BS, Ascii::DEL                ; the left arrow
    Key Ascii::HT, Ascii::HT, KEY_NONE                  ; the right arrow
    Key ' ', ' ', ' '
    Key '0', KEY_CASE, '}'
    Key '1', '!', KEY_NONE
    Key '2', '"', KEY_NONE
    Key '3', '#', KEY_NONE
    Key '4', '$', KEY_NONE
    Key '5', '%', KEY_NONE
    Key '6', '&', KEY_NONE
    Key '7', $27, '{'                                  ; an apostrophe with SHIFT
    Key '8', '(', '['
    Key '9', ')', ']'
    Key ':', '*', '~'
    Key ';', '+', KEY_REVIEW
    Key ',', '<', '_'
    Key '-', '=', '|'
    Key '.', '>', '^'
    Key '/', '?', $5C                                  ; a backslash with the control key
    Key Ascii::CR, Ascii::CR, KEY_NONE                  ; ENTER
    Key Ascii::FF, Ascii::FF, KEY_PRINTER               ; CLEAR
    Key KEY_MENU, KEY_MENU, KEY_BREAK                   ; BREAK

;; The size of <KeyTable>.
KEY_TABLE_SIZE = * - KeyTable
