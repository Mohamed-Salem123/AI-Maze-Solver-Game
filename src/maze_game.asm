.MODEL TINY
.CODE
ORG 100h

start:
        ; Clear screen
        mov ax, 0003h
        int 10h
        
        ; Hide cursor
        mov ah, 01h
        mov cx, 2000h
        int 10h
        
        ; Initialize player position
        mov byte ptr [player_x], 2
        mov byte ptr [player_y], 6
        
game_loop:
        ; Draw maze
        call draw_maze
        
        ; Draw player
        call draw_player
        
        ; Wait for key
        mov ah, 00h
        int 16h
        
        ; Check ESC
        cmp al, 27
        je exit_game
        
        ; Erase player
        call erase_player
        
        ; Check arrow keys
        cmp ah, 48h         ; Up
        je move_up
        cmp ah, 50h         ; Down
        je move_down
        cmp ah, 4Bh         ; Left
        je move_left
        cmp ah, 4Dh         ; Right
        je move_right
        
        jmp game_loop

move_up:
        cmp byte ptr [player_y], 6
        jle game_loop
        dec byte ptr [player_y]
        jmp check_win

move_down:
        cmp byte ptr [player_y], 10
        jge game_loop
        inc byte ptr [player_y]
        jmp check_win

move_left:
        cmp byte ptr [player_x], 2
        jle game_loop
        dec byte ptr [player_x]
        jmp check_win

move_right:
        cmp byte ptr [player_x], 19
        jge game_loop
        inc byte ptr [player_x]
        jmp check_win

check_win:
        ; Check if at goal (18, 10)
        mov al, byte ptr [player_x]
        cmp al, 18
        jne game_loop
        mov al, byte ptr [player_y]
        cmp al, 10
        jne game_loop
        
        ; Winner!
        call show_win
        jmp exit_game

exit_game:
        ; Show cursor
        mov ah, 01h
        mov cx, 0607h
        int 10h
        
        ; Clear screen
        mov ax, 0003h
        int 10h
        
        ; Exit
        mov ax, 4C00h
        int 21h

; Draw maze procedure
draw_maze:
        push ax
        push bx
        push cx
        push dx
        
        ; Title
        mov dh, 2
        mov dl, 28
        mov si, offset title_str
        call print_at
        
        ; Maze lines
        mov dh, 5
        mov dl, 2
        mov si, offset maze_line1
        call print_at
        
        mov dh, 6
        mov dl, 2
        mov si, offset maze_line2
        call print_at
        
        mov dh, 7
        mov dl, 2
        mov si, offset maze_line3
        call print_at
        
        mov dh, 8
        mov dl, 2
        mov si, offset maze_line4
        call print_at
        
        mov dh, 9
        mov dl, 2
        mov si, offset maze_line5
        call print_at
        
        mov dh, 10
        mov dl, 2
        mov si, offset maze_line6
        call print_at
        
        mov dh, 11
        mov dl, 2
        mov si, offset maze_line7
        call print_at
        
        ; Instructions
        mov dh, 13
        mov dl, 15
        mov si, offset controls_str
        call print_at
        
        mov dh, 14
        mov dl, 15
        mov si, offset goal_str
        call print_at
        
        pop dx
        pop cx
        pop bx
        pop ax
        ret

; Print string at position
print_at:
        push ax
        push bx
        
        mov ah, 02h
        mov bh, 0
        int 10h
        
print_loop:
        lodsb
        cmp al, 0
        je print_done
        
        mov ah, 0Eh
        mov bh, 0
        mov bl, 0Fh
        int 10h
        
        jmp print_loop
        
print_done:
        pop bx
        pop ax
        ret

; Draw player
draw_player:
        push ax
        push bx
        push dx
        
        mov dh, byte ptr [player_y]
        mov dl, byte ptr [player_x]
        mov ah, 02h
        mov bh, 0
        int 10h
        
        mov ah, 09h
        mov al, '@'
        mov bh, 0
        mov bl, 0Eh         ; Yellow
        mov cx, 1
        int 10h
        
        pop dx
        pop bx
        pop ax
        ret

; Erase player
erase_player:
        push ax
        push bx
        push dx
        
        mov dh, byte ptr [player_y]
        mov dl, byte ptr [player_x]
        mov ah, 02h
        mov bh, 0
        int 10h
        
        mov ah, 09h
        mov al, ' '
        mov bh, 0
        mov bl, 07h
        mov cx, 1
        int 10h
        
        pop dx
        pop bx
        pop ax
        ret

; Show win message
show_win:
        push ax
        push dx
        push si
        
        mov dh, 16
        mov dl, 25
        mov si, offset win_msg
        call print_at
        
        ; Wait for key
        mov ah, 00h
        int 16h
        
        pop si
        pop dx
        pop ax
        ret

; Data
title_str       db 'MAZE SOLVER GAME', 0
maze_line1      db '####################', 0
maze_line2      db '#                  #', 0
maze_line3      db '# #### ##### #### ##', 0
maze_line4      db '#    #     #       #', 0
maze_line5      db '#### # ### # ##### #', 0
maze_line6      db '#                 *#', 0
maze_line7      db '####################', 0
controls_str    db 'Arrow Keys = Move  ESC = Exit', 0
goal_str        db 'Get @ to the * to win!', 0
win_msg         db 'YOU WIN! Press any key...', 0

player_x        db 2
player_y        db 6

END start
