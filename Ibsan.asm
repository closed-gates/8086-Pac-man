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
    POSITIONS DW 6 DUP(0)    ; Last slot is a temporary search position
    ; Nafiz: pickup tiles, effect durations in playable ticks and catch score.
    ITEMS DW 32,60,404,432, 96,368
    POWER_LEFT DW 0
    BOOST_LEFT DW 0
    REQUESTED DW 0
    PHASE DB 0              ; Even slots for player, odd for one enemy
    HEADING DW 1
    RANDOM_STATE DW 1
    STATUS_TEXT DB 'CATCH 00000   POWER -   SPEED -'
    DIRECTIONS DW 1,-1,COLS,-COLS
    STARTED DB 0
    CHOICES DW 4 DUP(0)
    ACTOR_SLOT DW 0
    STEPS DW 0, 1, -1, COLS, -1
    LIVES DB 3
    GATE_TIME DW 73
    TURN_INDEX DW 2
    LAST_TICK DW 0
    TITLE_TEXT DB 'MAZE RUN                LIVES 3'
    HELP_TEXT DB 'Arrows or WASD          Esc quit'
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

    CALL PLACE_ITEMS
    CALL SHOW_STATUS
    CALL RESET_ACTORS
    CALL UPDATE_GATES
    CALL DRAW_ACTORS
    XOR AH,AH
    INT 1AH
    MOV LAST_TICK,DX
    MOV RANDOM_STATE,DX

POLL:
    MOV AH,01H
    INT 16H
    JNZ KEY_READY
    JMP CLOCK_CHECK
KEY_READY:
    XOR AH,AH
    INT 16H
    CMP AL,27
    JNE CHECK_LIVES
    JMP QUIT
CHECK_LIVES:
    CMP LIVES,0
    JE POLL
    OR AL,20H
    MOV BX,-COLS
    CMP AL,'w'
    JE WALK
    CMP AH,48H
    JE WALK
    MOV BX,COLS
    CMP AL,'s'
    JE WALK
    CMP AH,50H
    JE WALK
    MOV BX,-1
    CMP AL,'a'
    JE WALK
    CMP AH,4BH
    JE WALK
    MOV BX,1
    CMP AL,'d'
    JE WALK
    CMP AH,4DH
    JNE CLOCK_CHECK
WALK:
    MOV REQUESTED,BX
    CMP STARTED,0
    JNE CLOCK_CHECK
    CALL PLAYER_STEP        ; Start immediately, including after respawn
    XOR AH,AH
    INT 1AH
    MOV LAST_TICK,DX
    JMP POLL

CLOCK_CHECK:
    CMP LIVES,0
    JE IDLE
    XOR AH,AH
    INT 1AH
    MOV AX,DX
    SUB AX,LAST_TICK
    JE IDLE
    MOV LAST_TICK,DX
    ; Gates follow BIOS time even when waiting to start another life.
    SUB GATE_TIME,AX
    JA CHECK_STARTED
    MOV GATE_TIME,73
    XOR OPEN_GROUP,3
    CALL UPDATE_GATES
CHECK_STARTED:
    CMP STARTED,0
    JE IDLE
    CALL ADVANCE
IDLE:
    JMP POLL

QUIT:
    MOV AX,0003H
    INT 10H
    MOV AX,4C00H
    INT 21H
MAIN ENDP

; Buffer a turn until the next opening, continuing straight meanwhile.
PLAYER_STEP PROC
    XOR SI,SI
    MOV AX,POSITIONS[0]
    MOV BX,REQUESTED
    CALL TRY_MOVE
    JNC ACCEPT_TURN
    CMP STARTED,0
    JE PLAYER_DONE
    CMP BX,HEADING
    JE PLAYER_DONE
    MOV BX,HEADING
    CALL TRY_MOVE
    JC PLAYER_DONE
ACCEPT_TURN:
    MOV HEADING,BX
    MOV STARTED,1
    CALL CLEAR_TILE
    CALL COLLECT_ITEM
    CALL CONTACT
    JC PLAYER_DONE
    MOV AX,POSITIONS[0]
    MOV BX,0E40H
    CALL PUT_TILE
PLAYER_DONE:
    RET
PLAYER_STEP ENDP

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
    ; All non-wall tiles (including occupied gates) are walkable.
    CMP MAZE[DI],'#'
    JE BLOCKED
    OR SI,SI
    JZ ENTER_TILE
    CMP SI,10               ; Projection can look through enemies
    JE ENTER_TILE
    CALL CHECK_FREE
    JC BLOCKED
ENTER_TILE:
    MOV POSITIONS[SI],DI
    CLC
    RET
BLOCKED:
    STC
    RET
TRY_MOVE ENDP

; Test real destinations, including respawns. DI is a maze index.
CHECK_FREE PROC
    CMP DI,POSITIONS[2]
    JE OCCUPIED
    CMP DI,POSITIONS[4]
    JE OCCUPIED
    CMP DI,POSITIONS[6]
    JE OCCUPIED
    CMP DI,POSITIONS[8]
    JE OCCUPIED
    CLC
    RET
OCCUPIED:
    STC
    RET
CHECK_FREE ENDP

ADVANCE PROC
    ; Never burn multiple ticks of a pickup while the emulator is busy.
    MOV AX,1
    CALL TICK_EFFECTS
    INC PHASE
    TEST PHASE,1
    JNZ PATROL
    CMP BOOST_LEFT,0
    JNE PLAYER_DUE
    TEST PHASE,2
    JNZ WAIT_SLOT
PLAYER_DUE:
    CALL PLAYER_STEP
WAIT_SLOT:
    RET
PATROL:
    MOV SI,TURN_INDEX
    ADD TURN_INDEX,2
    CMP TURN_INDEX,10
    JB DO_STEP
    MOV TURN_INDEX,2
DO_STEP:
    CMP POSITIONS[SI],CELLS
    JNE ACTIVE_ENEMY
    ; Caught enemies sit out the effect. Never respawn on the player.
    CMP POWER_LEFT,0
    JNE NO_STEP
    MOV AX,HOME[SI]
    CMP AX,POSITIONS[0]
    JE NO_STEP
    MOV DI,AX
    CALL CHECK_FREE
    JC NO_STEP
    MOV POSITIONS[SI],AX
    JMP PAINT_ENEMY
ACTIVE_ENEMY:
    MOV AX,POSITIONS[SI]
    PUSH AX
    CALL MOVE_ENEMY
    POP AX
    JC NO_STEP
    CALL CLEAR_TILE
    MOV AX,POSITIONS[SI]
    CMP AX,POSITIONS[0]
    JNE PAINT_ENEMY
    CALL CONTACT
    RET
PAINT_ENEMY:
    CALL PAINT_X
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
    CMP POWER_LEFT,0
    JE HARMFUL
    MOV POSITIONS[SI],CELLS
    CALL ADD_CATCH
    JMP CHECK_ENEMY
HARMFUL:
    MOV BOOST_LEFT,0
    CALL SHOW_STATUS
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
    MOV STARTED,0
    MOV PHASE,0
    MOV REQUESTED,0
    MOV HEADING,1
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
    CMP AX,CELLS
    JE ERASE_NEXT
    CALL CLEAR_TILE
ERASE_NEXT:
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
    MOV BX,0F4FH
    CMP MAZE[DI],'O'
    JE PAINT_TILE
    MOV BX,0D2BH
    CMP MAZE[DI],'+'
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
    CMP AX,CELLS
    JE NEXT_X
    CALL PAINT_X
NEXT_X:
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
PAINT_X PROC
    MOV BX,0C58H
    CMP POWER_LEFT,0
    JE X_READY
    MOV BX,0958H            ; Blue X is edible
X_READY:
    ; Indicate pickups under an enemy using a steady background color.
    MOV DI,AX
    CMP MAZE[DI],'+'
    JNE CHECK_PELLET_BG
    OR BH,50H
    JMP SHOW_ENEMY
CHECK_PELLET_BG:
    CMP MAZE[DI],'O'
    JNE SHOW_ENEMY
    OR BH,70H
SHOW_ENEMY:
    CALL PUT_TILE
    RET
PAINT_X ENDP

PLACE_ITEMS PROC
    XOR SI,SI
ITEM_LOOP:
    MOV AX,ITEMS[SI]
    MOV DI,AX
    MOV MAZE[DI],'O'
    CMP SI,8
    JB ITEM_READY
    MOV MAZE[DI],'+'
ITEM_READY:
    CALL CLEAR_TILE
    ADD SI,2
    CMP SI,12
    JB ITEM_LOOP
    RET
PLACE_ITEMS ENDP

COLLECT_ITEM PROC
    MOV DI,POSITIONS[0]
    CMP MAZE[DI],'O'
    JNE TEST_SPEED
    MOV MAZE[DI],' '
    MOV POWER_LEFT,182       ; About 45 normal movement opportunities
    CALL DRAW_ENEMIES
    CALL SHOW_STATUS
    RET
TEST_SPEED:
    CMP MAZE[DI],'+'
    JNE ITEM_DONE
    MOV MAZE[DI],' '
    MOV BOOST_LEFT,110       ; 54 faster steps before expiration
    CALL SHOW_STATUS
ITEM_DONE:
    RET
COLLECT_ITEM ENDP

; AX is elapsed time. Saturate both countdowns at zero.
TICK_EFFECTS PROC
    CMP POWER_LEFT,0
    JE TICK_SPEED
    SUB POWER_LEFT,AX
    JA TICK_SPEED
    MOV POWER_LEFT,0
    PUSH AX
    CALL DRAW_ENEMIES
    CALL SHOW_STATUS
    POP AX
TICK_SPEED:
    CMP BOOST_LEFT,0
    JE EFFECT_DONE
    SUB BOOST_LEFT,AX
    JA EFFECT_DONE
    MOV BOOST_LEFT,0
    PUSH AX
    CALL SHOW_STATUS
    POP AX
EFFECT_DONE:
    RET
TICK_EFFECTS ENDP

; Increment the hundreds digit, carrying into the higher digits.
ADD_CATCH PROC
    MOV DI,8
CARRY_DIGIT:
    INC STATUS_TEXT[DI]
    CMP STATUS_TEXT[DI],'9'
    JBE SCORE_READY
    MOV STATUS_TEXT[DI],'0'
    DEC DI
    CMP DI,6
    JAE CARRY_DIGIT
SCORE_READY:
    CALL SHOW_STATUS
    RET
ADD_CATCH ENDP

SHOW_STATUS PROC
    MOV STATUS_TEXT[20],'-'
    CMP POWER_LEFT,0
    JE SPEED_FLAG
    MOV STATUS_TEXT[20],'*'
SPEED_FLAG:
    MOV STATUS_TEXT[30],'-'
    CMP BOOST_LEFT,0
    JE STATUS_READY
    MOV STATUS_TEXT[30],'*'
STATUS_READY:
    LEA BP,STATUS_TEXT
    MOV DX,1318H
    MOV CX,COLS
    MOV BL,0FH
    CALL PRINT_LINE
    RET
SHOW_STATUS ENDP

; Move directly on the first successful try. Carry means no move.
MOVE_ENEMY PROC
    CMP SI,4
    JE PATROL_LANE          ; Keep the horizontal route even while edible
    CMP POWER_LEFT,0
    JNE RANDOM_MOVE
    CMP SI,2                ; Left wanders, bottom-center pursues
    JE RANDOM_MOVE
    JMP TRACK_PLAYER
PATROL_LANE:
    MOV BX,STEPS[SI]        ; Fixed horizontal tunnel patrol
    CALL TRY_MOVE
    JNC PATROL_DONE
    NEG STEPS[SI]
    MOV BX,STEPS[SI]
    CALL TRY_MOVE
PATROL_DONE:
    RET
RANDOM_MOVE:
    ; Use high bits of a 16-bit linear congruential generator.
    MOV AX,RANDOM_STATE
    MOV BX,25173
    MUL BX
    ADD AX,13849
    MOV RANDOM_STATE,AX
    MOV CL,13
    SHR AX,CL
    AND AX,6
    MOV BP,AX
    MOV CX,4
RANDOM_TRY:
    MOV DI,BP
    MOV BX,DIRECTIONS[DI]
    MOV DX,STEPS[SI]
    NEG DX
    CMP BX,DX
    JE RANDOM_NEXT
    CALL TRY_MOVE
    JNC RANDOM_DONE
RANDOM_NEXT:
    ADD BP,2
    AND BP,6
    LOOP RANDOM_TRY
    MOV BX,STEPS[SI]
    NEG BX                  ; Backtrack only when boxed in
    CALL TRY_MOVE
    JC RANDOM_STUCK
RANDOM_DONE:
    MOV STEPS[SI],BX
    CLC
RANDOM_STUCK:
    RET
TRACK_PLAYER:
    MOV ACTOR_SLOT,SI
    MOV AX,POSITIONS[0]
    MOV POSITIONS[10],AX
    CMP SI,6
    JNE BEGIN_SEARCH
    ; Intercept up to four walkable tiles ahead of the player.
    MOV SI,10
    MOV BX,HEADING
    MOV CX,4
LOOK_AHEAD:
    CALL TRY_MOVE
    JC CHECK_TARGET
    LOOP LOOK_AHEAD

CHECK_TARGET:
    MOV AX,POSITIONS[10]
    CMP AX,POSITIONS[6]
    JNE BEGIN_SEARCH
    MOV SI,6
    STC                     ; Hold the interception point
    RET
BEGIN_SEARCH:
    ; Try the larger gap first. A successful step needs no second probe.
    MOV SI,ACTOR_SLOT
    MOV DL,COLS
    MOV AX,POSITIONS[10]
    DIV DL
    MOV CX,AX
    MOV AX,POSITIONS[SI]
    DIV DL
    SUB CL,AL
    MOV DX,COLS
    JNS Y_READY
    NEG CL
    NEG DX
Y_READY:
    SUB CH,AH
    MOV BX,1
    JNS GAP_READY
    NEG CH
    NEG BX
GAP_READY:
    CMP CH,CL
    JAE ORDER_READY
    XCHG BX,DX
ORDER_READY:
    MOV CHOICES[0],BX
    MOV CHOICES[2],DX
    NEG DX
    MOV CHOICES[4],DX
    NEG BX
    MOV CHOICES[6],BX
    MOV CX,STEPS[SI]
    NEG CX
    XOR BP,BP
TRY_DIRECTION:
    MOV DI,BP
    MOV BX,CHOICES[DI]
    CMP BX,CX
    JNE TRY_FORWARD
    MOV AX,POSITIONS[SI]
    ADD AX,BX
    CMP AX,POSITIONS[10]
    JNE SKIP_REVERSE
TRY_FORWARD:
    CALL TRY_MOVE
    JNC STEP_READY
SKIP_REVERSE:
    ADD BP,2
    CMP BP,8
    JB TRY_DIRECTION
    MOV BX,CX
    CALL TRY_MOVE
    JC STAY_PUT
STEP_READY:
    MOV STEPS[SI],BX
    CLC
STAY_PUT:
    RET
MOVE_ENEMY ENDP

; Mode 03h uses 80 columns, with one character/attribute word per cell.
PUT_TILE PROC
    MOV DL,COLS
    DIV DL
    MOV DL,AH
    MOV DH,AL
    ADD DH,4
    ADD DL,24
    CALL PUT_CHAR
    RET
PUT_TILE ENDP

PUT_CHAR PROC
    PUSH ES
    MOV AX,0B800H
    MOV ES,AX
    MOV AL,80
    MUL DH
    XOR DH,DH
    ADD AX,DX
    SHL AX,1
    MOV DI,AX
    MOV ES:[DI],BX
    POP ES
    RET
PUT_CHAR ENDP

PRINT_LINE PROC
    MOV AX,1300H
    XOR BH,BH
    INT 10H
    RET
PRINT_LINE ENDP
END MAIN
