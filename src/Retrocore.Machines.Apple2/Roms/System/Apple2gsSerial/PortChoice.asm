; retrocore: style=strict
;; Whose a port is, in ROM 03: the serial chip's or AppleTalk's.
;;
;; The Control Panel can give either port to the network, and the slots' pages call these for a program. They go on
;; through jumps in bank $E1.

;; BASIC's entry: calls <SerialBasicVector>, or for AppleTalk's port <NetworkBasicVector>.
;; In: X = the port's page
;; Keeps: A, X, Y, carry, overflow
.proc ChooseBasic
    php
    jsr ChoosePort
    bcs IsNetwork
    plp
    jml SerialBasicVector

    ;; AppleTalk has the port.
    IsNetwork:
    plp
    jml NetworkBasicVector
.endproc

;; Pascal's entry: calls <SerialPascalVector>, or for AppleTalk's port <NetworkPascalVector>.
;; In: X = the port's page
;; Keeps: A, X, Y, carry, overflow
.proc ChoosePascal
    php
    jsr ChoosePort
    bcs IsNetwork
    plp
    jml SerialPascalVector

    ;; AppleTalk has the port.
    IsNetwork:
    plp
    jml NetworkPascalVector
.endproc

;; The extended interface's entry. It does not look whose the port is, so its calls go to the serial chip.
.proc ChooseExtended
    jml SerialExtendedVector
.endproc

;; Finds whose a port is, from the Control Panel's setting of its connection.
;; In: X = the port's page
;; Out: carry = set when it is AppleTalk's; its <NetworkFlag> is negative then
;; Keeps: A, X, Y
.proc ChoosePort
    pha
    phx
    txa
    ror a
    ldx #SettingPrinterDevice - Settings
    bcs IsPrinter
    ldx #SettingModemDevice - Settings

    ;; The setting is 0 for a printer, 1 for a modem, and 2 or more for AppleTalk.
    IsPrinter:
    lda Settings,x
    cmp #SETTING_APPLETALK
    plx
    bcc Return
    lda #$80
    sta NetworkFlag,x

    ;; Returns the carry.
    Return:
    pla
    rts
.endproc
