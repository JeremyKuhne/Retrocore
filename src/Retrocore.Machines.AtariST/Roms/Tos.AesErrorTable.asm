; retrocore: style=strict
;; TOS: THE ALERTS FOR DEVICES
;;
;; Which alert the AES shows for a device's error. Tos.asm describes the system as a whole.

;; For a device's errors from -1 down to -18, the places of their alerts in <ErrorTexts>: bytes.
ErrorAlerts:
    .byte 4, 1, 1, 2, 1, 1, 2, 2, 4, 2, 2, 2, 0, 3, 4, 2, 6, 0
