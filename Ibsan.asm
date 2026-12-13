.MODEL SMALL
.STACK 100H
.DATA
    COLS EQU 31
    ROWS EQU 15
    CELLS EQU 465            ; 31 columns x 15 rows

    MAZE DB '##### ################### #####'
         DB '#       #             #       #'
         DB '# ### # # ##### ##### # # ### #'
         DB '      #     #     #     #      '
         DB '### # ##### # ### # ##### # ###'
         DB '#   #   #   #     #   #   #   #'
         DB '# ##### # # ####### # # ##### #'
         DB '                               '
         DB '# ### # ### ####### ### # ### #'
         DB '#   # #   #         #   # #   #'
         DB '### # ### # ### ### # ### # ###'
         DB '    #     #   # #   #     #    '
         DB '# ### # # ### # # ### # # ### #'
         DB '#       #             #       #'
         DB '##### ################### #####'

    ; Word offsets in each array: player 0, enemies 2,4,6,8.
    HOME DW 7*COLS+10, 7*COLS+4, 7*COLS+26, 3*COLS+5, 13*COLS+15
    POSITIONS DW 5 DUP(0)
    STEPS DW 0, 1, -1, COLS, -1
    LIVES DB 3
    GATE_TIME DW 73
    TURN_INDEX DW 2
    GLYPH DB 0
    LAST_TICK DW 0
    TITLE_TEXT DB 'MAZE RUN                LIVES 3'
    HELP_TEXT DB 'Arrow keys to move      Esc quit'
    END_TEXT DB 'GAME OVER     Press Esc to quit '

    ; Group A: upper left, center, lower right. Group B: opposite diagonal.
    GATES DW 102, 232, 364, 114, 348
    OPEN_GROUP DB 'A'

.CODE
MAIN PROC
    MOV AX,@DATA
    MOV DS,AX
    MOV ES,AX

    MOV AX,0003H
    INT 10H
    MOV AH,01H
    MOV CX,2000H
    INT 10H

    ; BIOS string output uses ES:BP, DH:DL and CX.
    LEA BP,TITLE_TEXT
    MOV DX,0218H
    MOV CX,COLS
    MOV BL,0FH
    CALL PRINT_LINE
    LEA BP,HELP_TEXT
    MOV DX,1518H
    MOV CX,32
    MOV BL,07H
    CALL PRINT_LINE
    LEA BP,MAZE
    MOV DX,0418H
    MOV CX,COLS
    MOV BL,0BH
DRAW_ROW:
    CALL PRINT_LINE
    ADD BP,COLS
    INC DH
    CMP DH,4+ROWS
    JB DRAW_ROW

    CALL RESET_ACTORS
    CALL UPDATE_GATES
    CALL DRAW_ACTORS
    XOR AH,AH
    INT 1AH
    MOV LAST_TICK,DX

POLL:
    MOV AH,01H
    INT 16H
    JZ CLOCK_CHECK
    XOR AH,AH
    INT 16H
    CMP AL,27
    JE QUIT
    CMP LIVES,0
    JE POLL
    MOV BX,-COLS
    CMP AH,48H
    JE WALK
    MOV BX,COLS
    CMP AH,50H
    JE WALK
    MOV BX,-1
    CMP AH,4BH
    JE WALK
    MOV BX,1
    CMP AH,4DH
    JNE CLOCK_CHECK
WALK:
    MOV AX,POSITIONS[0]
    XOR SI,SI
    CALL TRY_MOVE
    JC CLOCK_CHECK          ; No screen work for a blocked move
    CALL CLEAR_TILE         ; AX still holds the previous player tile
    CALL CONTACT
    JC CLOCK_CHECK
    MOV AX,POSITIONS[0]
    MOV BX,0E40H
    CALL PUT_TILE

CLOCK_CHECK:
    CMP LIVES,0
    JE POLL
    XOR AH,AH
    INT 1AH
    MOV AX,DX
    SUB AX,LAST_TICK
    JZ POLL
    MOV LAST_TICK,DX
    CALL ADVANCE
    JMP POLL

QUIT:
    MOV AX,0003H
    INT 10H
    MOV AX,4C00H
    INT 21H
MAIN ENDP

; Feature 3. SI selects the actor. BX is +/-1 or +/-COLS.
; Wrap at any open edge. AX holds the old tile for the caller.
TRY_MOVE PROC
    MOV DI,POSITIONS[SI]
    CMP BX,COLS
    JE VERTICAL
    CMP BX,-COLS
    JE VERTICAL
    PUSH AX
    MOV AX,DI
    MOV DL,COLS
    DIV DL                   ; AH = column
    MOV DL,AH
    POP AX
    CMP BX,-1
    JNE CHECK_RIGHT
    CMP DL,0
    JNE NORMAL_STEP
    ADD DI,30
    JMP CHECK_TILE
CHECK_RIGHT:
    CMP DL,30
    JNE NORMAL_STEP
    SUB DI,30
    JMP CHECK_TILE
VERTICAL:
    ADD DI,BX
    JS WRAP_TOP
    CMP DI,CELLS
    JB CHECK_TILE
    SUB DI,CELLS
    JMP CHECK_TILE
WRAP_TOP:
    ADD DI,CELLS
    JMP CHECK_TILE
NORMAL_STEP:
    ADD DI,BX
CHECK_TILE:
    CMP MAZE[DI],' '
    JE ENTER_TILE
    CMP MAZE[DI],'='
    JE ENTER_TILE
    CMP MAZE[DI],'!'        ; Waiting for the last occupant to leave
    JNE BLOCKED
ENTER_TILE:
    MOV POSITIONS[SI],DI
    CLC
    RET
BLOCKED:
    STC
    RET
TRY_MOVE ENDP

ADVANCE PROC
    ; Count real BIOS ticks even when the emulator runs slowly.
    SUB GATE_TIME,AX
    JA PATROL
    MOV GATE_TIME,73
    XOR OPEN_GROUP,3        ; ASCII 'A' and 'B' differ in the low two bits
    CALL UPDATE_GATES

    ; Move one enemy, then return to keyboard polling.
PATROL:
    MOV SI,TURN_INDEX
    ADD TURN_INDEX,2
    CMP TURN_INDEX,10
    JB DO_STEP
    MOV TURN_INDEX,2
DO_STEP:
    MOV AX,POSITIONS[SI]
    MOV BX,STEPS[SI]
    CALL TRY_MOVE
    JNC MOVED
    NEG STEPS[SI]
    MOV BX,STEPS[SI]
    CALL TRY_MOVE
    JC NO_STEP
MOVED:
    ; Leave the old X visible if another enemy shares that tile.
    CMP AX,POSITIONS[2]
    JE KEEP_TILE
    CMP AX,POSITIONS[4]
    JE KEEP_TILE
    CMP AX,POSITIONS[6]
    JE KEEP_TILE
    CMP AX,POSITIONS[8]
    JE KEEP_TILE
    CALL CLEAR_TILE
KEEP_TILE:
    MOV AX,POSITIONS[SI]
    CMP AX,POSITIONS[0]
    JNE PAINT_ENEMY
    CALL CONTACT
    RET
PAINT_ENEMY:
    MOV BX,0C58H
    CALL PUT_TILE
NO_STEP:
    RET
ADVANCE ENDP

; Feature 5. Resolve contact after either side moves.
CONTACT PROC
    MOV AX,POSITIONS[0]
    MOV SI,2
CHECK_ENEMY:
    CMP POSITIONS[SI],AX
    JE LOSE_LIFE
    ADD SI,2
    CMP SI,10
    JB CHECK_ENEMY
    CLC
    RET
LOSE_LIFE:
    XOR SI,SI
    CALL ERASE_ACTORS
    DEC LIVES
    MOV DX,0236H
    MOV BH,0EH
    MOV BL,LIVES
    ADD BL,'0'
    CALL PUT_CHAR
    CMP LIVES,0
    JE GAME_OVER
    CALL RESET_ACTORS
    CALL DRAW_ACTORS
    STC                     ; Screen already refreshed
    RET
GAME_OVER:
    CALL DRAW_ACTORS
    LEA BP,END_TEXT
    MOV DX,1518H
    MOV CX,32
    MOV BL,0CH
    CALL PRINT_LINE
    STC
    RET
CONTACT ENDP

RESET_ACTORS PROC
    MOV TURN_INDEX,2
    MOV STEPS[2],1
    MOV STEPS[4],-1
    MOV STEPS[6],COLS
    MOV STEPS[8],-1
    XOR SI,SI
RESET_ONE:
    MOV AX,HOME[SI]
    MOV POSITIONS[SI],AX
    ADD SI,2
    CMP SI,10
    JB RESET_ONE
    RET
RESET_ACTORS ENDP

ERASE_ACTORS PROC
ERASE_ONE:
    MOV AX,POSITIONS[SI]
    CALL CLEAR_TILE
    ADD SI,2
    CMP SI,10
    JB ERASE_ONE
    RET
ERASE_ACTORS ENDP

CLEAR_TILE PROC
    MOV DI,AX
    MOV BX,0720H
    CMP MAZE[DI],' '
    JE PAINT_TILE
    MOV BX,0A3DH            ; Green = open
    CMP MAZE[DI],'='
    JE PAINT_TILE
    MOV MAZE[DI],'#'
    MOV BX,0C23H            ; Red # closed
PAINT_TILE:
    CALL PUT_TILE
    RET
CLEAR_TILE ENDP

; Mark a closing gate pending until CLEAR_TILE runs on departure.
UPDATE_GATES PROC
    XOR SI,SI
NEXT_GATE:
    MOV DI,GATES[SI]
    MOV AL,'A'
    CMP SI,6
    JB SET_GROUP
    MOV AL,'B'
SET_GROUP:
    MOV MAZE[DI],'='
    CMP AL,OPEN_GROUP
    JE CHECK_OCCUPANTS
    MOV MAZE[DI],'!'
CHECK_OCCUPANTS:
    MOV AX,DI
    CMP AX,POSITIONS[0]
    JE SKIP_GATE
    CMP AX,POSITIONS[2]
    JE SKIP_GATE
    CMP AX,POSITIONS[4]
    JE SKIP_GATE
    CMP AX,POSITIONS[6]
    JE SKIP_GATE
    CMP AX,POSITIONS[8]
    JE SKIP_GATE
    CALL CLEAR_TILE
SKIP_GATE:
    ADD SI,2
    CMP SI,10
    JB NEXT_GATE
    RET
UPDATE_GATES ENDP

DRAW_ENEMIES PROC
    MOV SI,2
DRAW_ENEMY:
    MOV AX,POSITIONS[SI]
    MOV BX,0C58H            ; Red X
    CALL PUT_TILE
    ADD SI,2
    CMP SI,10
    JB DRAW_ENEMY
    RET
DRAW_ENEMIES ENDP

DRAW_ACTORS PROC
    CALL DRAW_ENEMIES
    MOV AX,POSITIONS[0]
    MOV BX,0E40H            ; Yellow @
    CALL PUT_TILE
    RET
DRAW_ACTORS ENDP

; AX = map index, BH = color, BL = character
PUT_TILE PROC
    MOV DL,COLS
    DIV DL
    MOV DH,AL
    MOV DL,AH
    ADD DH,4
    ADD DL,24
    CALL PUT_CHAR
    RET
PUT_TILE ENDP

PUT_CHAR PROC
    ; One BIOS call positions and writes the colored character.
    MOV GLYPH,BL
    MOV BL,BH
    LEA BP,GLYPH
    MOV CX,1
    CALL PRINT_LINE
    RET
PUT_CHAR ENDP

PRINT_LINE PROC
    MOV AX,1300H
    XOR BH,BH
    INT 10H
    RET
PRINT_LINE ENDP
END MAIN
