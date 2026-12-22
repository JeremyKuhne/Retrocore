; retrocore: style=strict
;; Where the functions lower in bank $FF begin that the Monitor calls: the dispatcher, and the near calls to the
;; Monitor in bank $00. For ROM 01 their source is Apple2gsFunctions.asm.
.if ROM_VERSION = 0

;; The firmware's dispatcher: runs the function whose number is in Y.
DispatchFunction = $FF9F62

;; Calls <Apple2gsMonitor:CharacterOut> in bank $00 for firmware that runs in this bank.
CallCharacterOut = $A8D1

;; Calls <ScreenOut> in bank $00 for firmware that runs in this bank.
CallScreenOut = $A8D6

;; Calls <Apple2gsMonitor:ResetScreenAndHooks> in bank $00 for firmware that runs in this bank.
CallResetScreen = $A8F3
.elseif ROM_VERSION = 1

;; The firmware's dispatcher: runs the function whose number is in Y.
DispatchFunction = $FF9F88

;; Calls <Apple2gsMonitor:CharacterOut> in bank $00 for firmware that runs in this bank.
CallCharacterOut = $A959

;; Calls <ScreenOut> in bank $00 for firmware that runs in this bank.
CallScreenOut = $A95E

;; Calls <Apple2gsMonitor:ResetScreenAndHooks> in bank $00 for firmware that runs in this bank.
CallResetScreen = $A97B
.else

;; A JML in memory to the firmware's dispatcher, which runs the function whose number is in Y;
;; <SetFirmwareVectors> puts it there.
DispatchFunction = $E10198

;; Calls <Apple2gsMonitor:CharacterOut> in bank $00 for firmware that runs in this bank.
CallCharacterOut = $A9D1

;; Calls <ScreenOut> in bank $00 for firmware that runs in this bank.
CallScreenOut = $A9D6

;; Calls <Apple2gsMonitor:ResetScreenAndHooks> in bank $00 for firmware that runs in this bank.
CallResetScreen = $A9F3
.endif
