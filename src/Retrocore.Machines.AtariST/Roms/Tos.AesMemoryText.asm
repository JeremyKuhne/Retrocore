; retrocore: style=strict
;; TOS: THE TEXT WITHOUT MEMORY
;;
;; What the start of the AES says when there is no memory for its resources. Tos.asm describes the system as a whole.

;; The text without memory for the resources.
NoResourceMemory:
    .byte "Unable to install resource !", 0, 0
