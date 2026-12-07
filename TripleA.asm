list        p=16f877a
    include     <p16f877a.inc>

    __CONFIG _FOSC_XT & _WDTE_OFF & _PWRTE_ON & _BOREN_OFF & _LVP_OFF

;===============================================
; VARIABLES
;===============================================
    cblock  0x20
        PWM_STATE           ; 0 = ON phase, 1 = OFF phase
        PULSE_WIDTH_H       ; High byte of pulse width ticks
        PULSE_WIDTH_L       ; Low byte of pulse width ticks
        OFF_TIME_H          ; High byte of OFF time ticks
        OFF_TIME_L          ; Low byte of OFF time ticks
        DEGREES             ; The number of degrees to rotate
        TEMP_W              ; Temporary storage for W
        TEMP_STATUS         ; Temporary storage for STATUS
        TEMP_PCLATH         ; Temporary storage for PCLATH
        ROW_INDEX           ; Temporary storage for row index
        COLUMN_INDEX        ; Temporary storage for column index
        TEMP                ; Temporary storage for computations
        DEBUG_ME_PLS        ; Debug variables used for Proteus
        COLUMN_DEBUG        ; Debug variables used for Proteus
        ROW_DEBUG           ; Debug variables used for Proteus
        DIGIT_100           ; Hundreds digit for 7-seg display
        DIGIT_10            ; Tens digit for 7-seg display
        DIGIT_1             ; Ones digit for 7-seg display
        TEMP_VAL            ; Temporary value for digit conversion
        DELAY_COUNTER       ; Counter for delay routine
        ENTER_CON           ; Controls flags for entering the user input
        USER_INPUT          ; The input's built value
    endc



;===============================================
; CONSTANTS
;===============================================
    SERVO_PIN       equ     0         ; RC0 will be our PWM output
    PERIOD          equ     D'20000'  ; 20ms total period in ticks
    KEYPAD_ENABLED  equ     0
    KEY_END_INPUT   equ     D'15'     ; If the user presses # or *, submit the input

;===============================================
; RESET VECTOR
;===============================================
org     0x0000
goto    MAIN

;===============================================
; INTERRUPT VECTOR
;===============================================
org     0x0004
goto    ISR

;===============================================
; MAIN PROGRAM
;===============================================
MAIN:

    ; 7-segment display setup
    banksel TRISD
    movlw   0               ; PORTD all outputs (7-segment data a-g, DP)
    movwf   TRISD

    banksel TRISC
    bcf     TRISC, 0            ; RC0 output (servo PWM)
    bcf     TRISC, 1            ; RC1 output (digit 1)
    bcf     TRISC, 2            ; RC2 output (digit 2)
    bcf     TRISC, 3            ; RC3 output (digit 3)
    bcf     TRISC, 4            ; RC4 output (digit 4)

    banksel PORTD
    movlw   0                   ; PORTD all outputs (7-segment data a-g, DP)
    movwf   PORTD

    banksel PORTC
    movlw   B'00011110'         ; Clear digit selects (RC1-RC4), keep RC0 clear for servo
    andwf   PORTC, F

    bsf     ENTER_CON, 0

    ; Keypad setup code
    banksel TRISB
    movlw   B'11110000'
    movwf   TRISB
    banksel OPTION_REG
    bcf     OPTION_REG, NOT_RBPU   ; enable PORTB weak pull-ups (RB4..RB7)


    banksel PORTB
    movlw   0
    movwf   PORTB

    movf    PORTB, W

    bcf     INTCON, RBIF
    bsf     INTCON, RBIE
    bsf     INTCON, GIE
    bcf     INTCON, INTF
    bsf     INTCON, PEIE

    ; Setup PORTC - RC0 as output for servo
	banksel TRISC
	bcf     TRISC, SERVO_PIN        ; RC0 = output

	banksel PORTC
	bcf     PORTC, SERVO_PIN        ; Start

    goto    MAIN_LOOP

START_ROTATING:

    ; Get high byte of timer load value
 	movf    DEGREES, W
 	;addlw   -D'8'
	call    GET_PULSE_HIGH
	movwf   PULSE_WIDTH_H

	; Get low byte of timer load value
 	movf    DEGREES, W
 	;addlw   -D'8'
	call    GET_PULSE_LOW
	movwf   PULSE_WIDTH_L

	; Get OFF time HIGH
	movf    DEGREES, W
 	;addlw   -D'8'
 	call    GET_OFF_HIGH
	movwf   OFF_TIME_H

	; Get OFF time LOW
	movf    DEGREES, W
 	;addlw   -D'8'
 	call    GET_OFF_LOW
	movwf   OFF_TIME_L

    ; Configure Timer1: internal clock, 1:1 prescaler
    banksel T1CON
    movlw   b'00000000'             ; Timer1 OFF initially, 1:1 prescale
    movwf   T1CON

    ; Enable Timer1 interrupt
    banksel PIE1
    bsf     PIE1, TMR1IE            ; Enable Timer1 interrupt

    banksel PIR1
    bcf     PIR1, TMR1IF            ; Clear any pending interrupt

    ; Enable peripheral interrupts
    bsf     INTCON, PEIE

    ; Start first PWM cycle - ON phase
    movlw   0x00
    movwf   PWM_STATE               ; State = ON

    banksel PORTC
    bsf     PORTC, SERVO_PIN        ; Pin HIGH

    ; Load Timer1 for ON duration
    banksel TMR1H
    movf    PULSE_WIDTH_H, W
    movwf   TMR1H
    movf    PULSE_WIDTH_L, W
    movwf   TMR1L

    ; Start Timer1
    banksel T1CON
    bsf     T1CON, TMR1ON
    return

MAIN_LOOP:
    ; Display 7-seg, wait for keypad input
    call    DISPLAY_DIGITS
    goto    MAIN_LOOP

ISR:
    movwf   TEMP_W
    movf    STATUS, W
    movwf   TEMP_STATUS

    movf    PCLATH, W
    movwf   TEMP_PCLATH
    clrf    PCLATH
    ; Check if peripheral interrupts are enabled
    btfss   INTCON, RBIF
    ; Check if it's Timer1 interrupt
    ; If not, exit
    goto    TIMER_ISR

KEYPAD_ISR:
    movf    PORTB, W
    movwf   ROW_INDEX

    banksel PORTB
    clrf    PORTB

    banksel TRISB
    movlw   B'00001110'
    movwf   TRISB
    banksel PORTB
    movf    PORTB, W

    movwf   COLUMN_INDEX

    call    READ_COLUMN
    call    READ_ROW
    call    COMPUTE_VALUE

    ; Detect key unpressing
    xorlw   0xFF
    btfsc   STATUS, Z
    goto    IGNORE_KEY_UNPRESS ; Ignore key unpress
    xorlw   0xFF

    btfsc   ENTER_CON, 0
    call    APPEND_DIGIT

IGNORE_KEY_UNPRESS:

    banksel TRISB
    movlw   b'11110000'
    movwf   TRISB
    banksel PORTB
    clrf    PORTB
    movf    PORTB, W


    bcf     INTCON, RBIF
    goto    ISR_EXIT


TIMER_ISR:
    banksel PIR1
    btfss   PIR1, TMR1IF
    goto    ISR_EXIT

    bcf     PIR1, TMR1IF            ; Clear interrupt flag

    movf    PWM_STATE, F
    btfss   STATUS, Z               ; If STATE == 0, we were ON
    goto    END_OFF_PHASE

;-- End of ON phase: go LOW, start OFF phase --
START_OFF_PHASE:
    banksel PORTC
    bcf     PORTC, SERVO_PIN        ; Pin LOW

    movlw   0x01
    movwf   PWM_STATE               ; State = OFF

    ; Load Timer1 for OFF duration
    banksel T1CON
    bcf     T1CON, TMR1ON           ; Stop timer to load

    banksel TMR1H
    movf    OFF_TIME_H, W
    movwf   TMR1H
    movf    OFF_TIME_L, W
    movwf   TMR1L

    banksel T1CON
    bsf     T1CON, TMR1ON           ; Restart timer

    goto    ISR_EXIT

;-- End of OFF phase: go HIGH, start new cycle --
END_OFF_PHASE:
    banksel PORTC
    bsf     PORTC, SERVO_PIN        ; Pin HIGH

    movlw   0x00
    movwf   PWM_STATE               ; State = ON

    ; Load Timer1 for ON duration
    banksel T1CON
    bcf     T1CON, TMR1ON           ; Stop timer to load

    banksel TMR1H
    movf    PULSE_WIDTH_H, W
    movwf   TMR1H
    movf    PULSE_WIDTH_L, W
    movwf   TMR1L

    banksel ENTER_CON
    bsf     ENTER_CON, 0

    clrf    USER_INPUT


    banksel T1CON
    bsf     T1CON, TMR1ON           ; Restart timer

ISR_EXIT:
    movf    TEMP_PCLATH, W
    movwf   PCLATH
    movf    TEMP_STATUS, W
    movwf   STATUS
    movf    TEMP_W, W
    retfie

READ_COLUMN:
    ; Compute column
    btfss   COLUMN_INDEX, 3
    movlw   0
    btfss   COLUMN_INDEX, 2
    movlw   1
    btfss   COLUMN_INDEX, 1
    movlw   2
    movwf   COLUMN_INDEX
    return

READ_ROW:
    ; Compute row
    btfss   ROW_INDEX, 7
    movlw   0
    btfss   ROW_INDEX, 6
    movlw   1
    btfss   ROW_INDEX, 5
    movlw   2
    btfss   ROW_INDEX, 4
    movlw   3
    movwf   ROW_INDEX
    movwf   ROW_DEBUG
    return

COMPUTE_VALUE:
    movf    ROW_INDEX, W
    addwf   ROW_INDEX, W
    addwf   ROW_INDEX, W
    addwf   COLUMN_INDEX, W      ; W = 3*row + col

    movwf   TEMP                  ; TEMP = index

    ; if index >= 12 -> treat as unpressing/invalid
    movlw   0x0C
    subwf   TEMP, W
    btfsc   STATUS, C
    goto    INVALID_KEY

    movf    TEMP, W
    call    KEYPAD_TABLE
    return

INVALID_KEY:
    movlw   0xFF
    return

APPEND_DIGIT:
    ; Check if W == KEY_END_INPUT
    ; if true:
    ;   goto SUBMIT_USER_INPUT
    ; else continue

    ; Save W to TEMP
    movwf   TEMP

    sublw   KEY_END_INPUT
    btfsc   STATUS, Z
    goto    SUBMIT_USER_INPUT

    ; Restore W from TEMP
    movf    TEMP, W

    ; First cycle:
    ; USER_INPUT = 0
    ; W = 8
    ; ===> USER_INPUT = 8
    ;
    ; Second cycle:
    ; USER_INPUT = 8
    ; W = 2
    ; ===> USER_INPUT = 82
    ;
    addwf   USER_INPUT, W
    addwf   USER_INPUT, W
    addwf   USER_INPUT, W
    addwf   USER_INPUT, W
    addwf   USER_INPUT, W
    addwf   USER_INPUT, W
    addwf   USER_INPUT, W
    addwf   USER_INPUT, W
    addwf   USER_INPUT, W
    addwf   USER_INPUT, W
    movwf   USER_INPUT

    ; if USER_INPUT > 18 -> submit
;    movf    USER_INPUT, W     ; W = USER_INPUT
;    sublw   D'18'             ; W = 18 - USER_INPUT
;    btfss   STATUS, C         ; C=0 means USER_INPUT > 18
;    goto    SUBMIT_USER_INPUT

    movf    USER_INPUT, W
    movwf   DEGREES
    return

SUBMIT_USER_INPUT:
    movf    USER_INPUT, W
    movwf   DEGREES
    bcf     ENTER_CON, 0
    call    START_ROTATING

    return

KEYPAD_TABLE:
    movwf   TEMP
    movf    TEMP, W
    addwf   PCL, F
    retlw   0x01
    retlw   0x02
    retlw   0x03
    retlw   0x04
    retlw   0x05
    retlw   0x06
    retlw   0x07
    retlw   0x08
    retlw   0x09
    retlw   0x0F
    retlw   0x00
    retlw   0x0F

; The servo lookup table
    include <servo_lookup.inc>

;===============================================
; 7-SEGMENT DISPLAY ROUTINES
;===============================================

; -------------------------
; Convert DEGREES to 3 digits
; -------------------------
CONVERT_TO_DIGITS:
        movf    DEGREES, W
        movwf   TEMP_VAL

        ; Extract hundreds digit
        clrf    DIGIT_100
DIV_100:
        movf    TEMP_VAL, W
        sublw   d'99'
        btfsc   STATUS, C       ; If TEMP_VAL < 100, done
        goto    EXTRACT_TENS

        movlw   d'100'
        subwf   TEMP_VAL, F
        incf    DIGIT_100, F
        goto    DIV_100

EXTRACT_TENS:
        ; Extract tens digit
        clrf    DIGIT_10
DIV_10:
        movf    TEMP_VAL, W
        sublw   d'9'
        btfsc   STATUS, C       ; If TEMP_VAL < 10, done
        goto    EXTRACT_ONES

        movlw   d'10'
        subwf   TEMP_VAL, F
        incf    DIGIT_10, F
        goto    DIV_10

EXTRACT_ONES:
        ; Ones digit
        movf    TEMP_VAL, W
        movwf   DIGIT_1
        return

DISPLAY_DIGITS:
        ; Convert DEGREES to individual digits
        call    CONVERT_TO_DIGITS

DIGITS_DISPLAY_PROCESS:
        ; all digits OFF (RC1..RC4 = 1)
        banksel PORTC
        bsf     PORTC,1
        bsf     PORTC,2
        bsf     PORTC,3
        bsf     PORTC,4

        ; ---- digit 2 (hundreds) ----
        banksel PORTD
        clrf    PORTD
        movf    DIGIT_100, W
        call    SEG_DISPLAY_TABLE
        movwf   PORTD

        banksel PORTC
        bcf     PORTC,2
        call    DELAY_5MS
        bsf     PORTC,2

        ; ---- digit 3 (tens) ----
        banksel PORTD
        clrf    PORTD
        movf    DIGIT_10, W
        call    SEG_DISPLAY_TABLE
        movwf   PORTD

        banksel PORTC
        bcf     PORTC,3
        call    DELAY_5MS
        bsf     PORTC,3

        ; ---- digit 4 (ones) ----
        banksel PORTD
        clrf    PORTD
        movf    DIGIT_1, W
        call    SEG_DISPLAY_TABLE
        movwf   PORTD

        banksel PORTC
        bcf     PORTC,4
        call    DELAY_5MS
        bsf     PORTC,4

        return


; -------------------------
; Delay ~5 ms
; -------------------------
DELAY_5MS:
        movlw   d'250'
        movwf   DELAY_COUNTER

REPEAT:
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop

        decfsz  DELAY_COUNTER, f
        goto    REPEAT
        return

; -------------------------
; 7-Segment Lookup Table (Common Anode - inverted, 0=ON, 1=OFF)
; Bit mapping: RD7=a, RD6=b, RD5=c, RD4=d, RD3=e, RD2=f, RD1=g, RD0=DP
; Pattern:      abcdefg.
; -------------------------
        org     0x0600
SEG_DISPLAY_TABLE:
        movwf   TEMP            ; Save W temporarily
        movlw   HIGH(SEG_DISPLAY_TABLE)
        movwf   PCLATH          ; Set correct page
        movf    TEMP, W         ; Restore W
        addwf   PCL, F
        retlw   b'11111100'    ; 0 = abcdef (inverted)
        retlw   b'01100000'    ; 1 = bc (inverted)
        retlw   b'11011010'    ; 2 = abdeg (inverted)
        retlw   b'11110010'    ; 3 = abcdg (inverted)
        retlw   b'01100110'    ; 4 = bcfg (inverted)
        retlw   b'10110110'    ; 5 = acdfg (inverted)
        retlw   b'10111110'    ; 6 = acdefg (inverted)
        retlw   b'11100000'    ; 7 = abc (inverted)
        retlw   b'11111110'    ; 8 = abcdefg (inverted)
        retlw   b'11110110'    ; 9 = abcdfg (inverted)

END
