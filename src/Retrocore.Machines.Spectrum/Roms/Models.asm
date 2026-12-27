; retrocore: style=strict

;; The machines whose ROMs these sources make, for `MODEL`.

;; The ZX Spectrum of 16K and 48K.
MODEL_48K = 0
;; The ZX Spectrum 128.
MODEL_128K = 1
;; Amstrad's +2, the grey one.
MODEL_PLUS2 = 2
;; Amstrad's +2A and +3, whose ROMs are the same.
MODEL_PLUS3 = 3

.assert MODEL >= MODEL_48K && MODEL <= MODEL_PLUS3, "MODEL is 0, 1, 2 or 3, for the MODEL_ names."
