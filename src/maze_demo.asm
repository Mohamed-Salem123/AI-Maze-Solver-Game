; Simple Maze Game Demo - Working Version
; Compiles with JWASM to create a .COM file

.MODEL TINY
.CODE
ORG 100h

start:
    ; Set video mode to 80x25 text
    MOV AH, 00h
    MOV AL, 03h
    INT 10h
    
    ; Hide cursor
    MOV AH, 01h
    MOV CX, 2000h
    INT 10h
    
    ; Draw title
    MOV DH, 2
    MOV DL, 25
    LEA SI, title_msg
    CALL print_string
    
    ; Draw simple maze
    MOV DH, 5
    MOV DL, 30
    LEA SI, maze_line1
    CALL print_string
    
    MOV DH, 6
    MOV DL, 30
    LEA SI, maze_line2
    CALL print_string
    
    MOV DH, 7
    MOV DL, 30
    LEA SI, maze_line3
    CALL print_string
    
    MOV DH, 8
    MOV DL, 30
    LEA SI, maze_line4
    CALL print_string
    
    MOV DH, 9
    MOV DL, 30
    LEA SI, maze_line5
    CALL print_string
    
    ; Draw instructions
    MOV DH, 12
    MOV DL, 20
    LEA SI, instructions
    CALL print_string
    
    MOV DH, 13
    MOV DL, 20
    LEA SI, controls
    CALL print_string
    
    MOV DH, 15
    MOV DL, 20
    LEA SI, demo_msg
    CALL print_string
    
    ; Initialize player position
    MOV BYTE PTR [player_x], 31
    MOV BYTE PTR [player_y], 6
    
game_loop:
    ; Draw player
    CALL draw_player
    
    ; Check for key press
    MOV AH, 01h
    INT 16h
    JZ game_loop
    
    ; Get key
    MOV AH, 00h
    INT 16h
    
    ; Check for ESC
    CMP AL, 27
    JE exit_game
    
    ; Erase old player position
    CALL erase_player
    
    ; Check arrow keys
    CMP AH, 48h         ; Up arrow
    JE move_up
    CMP AH, 50h         ; Down arrow
    JE move_down
    CMP AH, 4Bh         ; Left arrow
    JE move_left
    CMP AH, 4Dh         ; Right arrow
    JE move_right
    
    JMP game_loop

move_up:
    DEC BYTE PTR [player_y]
    JMP game_loop
    
move_down:
    INC BYTE PTR [player_y]
    JMP game_loop
    
move_left:
    DEC BYTE PTR [player_x]
    JMP game_loop
    
move_right:
    INC BYTE PTR [player_x]
    JMP game_loop

exit_game:
    ; Restore cursor
    MOV AH, 01h
    MOV CX, 0607h
    INT 10h
    
    ; Clear screen
    MOV AH, 00h
    MOV AL, 03h
    INT 10h
    
    ; Exit to DOS
    MOV AH, 4Ch
    INT 21h

; Subroutines
print_string:
    PUSH AX
    PUSH BX
    PUSH DX
    
    MOV AH, 02h
    MOV BH, 0
    INT 10h
    
print_loop:
    LODSB
    CMP AL, 0
    JE print_done
    
    MOV AH, 09h
    MOV BH, 0
    MOV BL, 0Fh
    MOV CX, 1
    INT 10h
    
    INC DL
    MOV AH, 02h
    INT 10h
    
    JMP print_loop
    
print_done:
    POP DX
    POP BX
    POP AX
    RET

draw_player:
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    MOV DH, BYTE PTR [player_y]
    MOV DL, BYTE PTR [player_x]
    MOV AH, 02h
    MOV BH, 0
    INT 10h
    
    MOV AH, 09h
    MOV AL, '@'
    MOV BH, 0
    MOV BL, 0Eh         ; Yellow
    MOV CX, 1
    INT 10h
    
    POP DX
    POP CX
    POP BX
    POP AX
    RET

erase_player:
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    MOV DH, BYTE PTR [player_y]
    MOV DL, BYTE PTR [player_x]
    MOV AH, 02h
    MOV BH, 0
    INT 10h
    
    MOV AH, 09h
    MOV AL, ' '
    MOV BH, 0
    MOV BL, 07h
    MOV CX, 1
    INT 10h
    
    POP DX
    POP CX
    POP BX
    POP AX
    RET

; Data
title_msg       DB "MAZE SOLVER GAME - DEMO", 0
maze_line1      DB "####################", 0
maze_line2      DB "# @              * #", 0
maze_line3      DB "# #### ##### #### #", 0
maze_line4      DB "#                 #", 0
maze_line5      DB "####################", 0
instructions    DB "Use Arrow Keys to move the @ to the *", 0
controls        DB "Press ESC to exit", 0
demo_msg        DB "This is a simplified demo version", 0

player_x        DB 31
player_y        DB 6

END start
