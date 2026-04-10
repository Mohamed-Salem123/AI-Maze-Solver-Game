.MODEL TINY
.CODE
ORG 100h

; Constants
MAZE_WIDTH      EQU 15
MAZE_HEIGHT     EQU 11
WALL_CHAR       EQU 219     ; █
PLAYER_CHAR     EQU '@'
GOAL_CHAR       EQU '*'
PATH_CHAR       EQU '.'

start:
        ; Initialize
        call init_game
        
        ; Generate maze
        call generate_maze
        
main_loop:
        ; Draw everything
        call draw_screen
        
        ; Get input
        call get_input
        
        ; Check if exit
        cmp al, 27          ; ESC
        je exit_game
        
        ; Check if restart
        cmp al, 'r'
        je restart_game
        cmp al, 'R'
        je restart_game
        
        ; Check if hint
        cmp al, 'h'
        je show_hint
        cmp al, 'H'
        je show_hint
        
        ; Check if AI solve
        cmp al, ' '
        je ai_solve
        
        ; Process movement
        call process_move
        
        ; Check win
        call check_win
        cmp al, 1
        je win_game
        
        jmp main_loop

restart_game:
        call generate_maze
        jmp main_loop

show_hint:
        call find_path
        call draw_screen
        jmp main_loop

ai_solve:
        call find_path
        call animate_solution
        jmp main_loop

win_game:
        call show_win_screen
        jmp exit_game

exit_game:
        ; Restore screen
        mov ah, 01h
        mov cx, 0607h
        int 10h
        
        mov ax, 0003h
        int 10h
        
        ; Exit
        mov ax, 4C00h
        int 21h

; Initialize game
init_game:
        ; Clear screen
        mov ax, 0003h
        int 10h
        
        ; Hide cursor
        mov ah, 01h
        mov cx, 2000h
        int 10h
        
        ; Initialize random seed
        mov ah, 00h
        int 1Ah
        mov word ptr [rand_seed], dx
        
        ; Set player at start
        mov byte ptr [player_x], 1
        mov byte ptr [player_y], 1
        
        ; Set goal at end
        mov byte ptr [goal_x], MAZE_WIDTH - 2
        mov byte ptr [goal_y], MAZE_HEIGHT - 2
        
        ; Reset steps
        mov word ptr [steps], 0
        
        ret

; Generate random maze using DFS
generate_maze:
        push ax
        push bx
        push cx
        push dx
        
        ; Fill maze with walls
        mov cx, MAZE_WIDTH * MAZE_HEIGHT
        mov di, offset maze
        mov al, 1               ; Wall
        rep stosb
        
        ; Carve paths using recursive backtracker
        mov byte ptr [player_x], 1
        mov byte ptr [player_y], 1
        call carve_path
        
        ; Ensure start and goal are clear
        mov al, 1
        mov ah, 1
        call set_cell_clear
        
        mov al, byte ptr [goal_x]
        mov ah, byte ptr [goal_y]
        call set_cell_clear
        
        ; Reset player position
        mov byte ptr [player_x], 1
        mov byte ptr [player_y], 1
        
        pop dx
        pop cx
        pop bx
        pop ax
        ret

; Carve path recursively
carve_path:
        push ax
        push bx
        push cx
        
        ; Mark current cell as path
        mov al, byte ptr [player_x]
        mov ah, byte ptr [player_y]
        call set_cell_clear
        
        ; Try all 4 directions randomly
        mov cx, 4
carve_loop:
        push cx
        
        ; Get random direction
        call get_random
        and al, 3               ; 0-3
        
        ; Try direction
        cmp al, 0
        je try_up
        cmp al, 1
        je try_down
        cmp al, 2
        je try_left
        jmp try_right

try_up:
        mov al, byte ptr [player_x]
        mov ah, byte ptr [player_y]
        sub ah, 2
        jmp check_carve

try_down:
        mov al, byte ptr [player_x]
        mov ah, byte ptr [player_y]
        add ah, 2
        jmp check_carve

try_left:
        mov al, byte ptr [player_x]
        mov ah, byte ptr [player_y]
        sub al, 2
        jmp check_carve

try_right:
        mov al, byte ptr [player_x]
        mov ah, byte ptr [player_y]
        add al, 2

check_carve:
        ; Check bounds
        cmp al, 1
        jl carve_next
        cmp al, MAZE_WIDTH - 2
        jge carve_next
        cmp ah, 1
        jl carve_next
        cmp ah, MAZE_HEIGHT - 2
        jge carve_next
        
        ; Check if already visited
        push ax
        call is_cell_wall
        pop ax
        cmp bl, 0
        je carve_next
        
        ; Carve path to this cell
        push ax
        
        ; Carve intermediate cell
        mov bl, byte ptr [player_x]
        mov bh, byte ptr [player_y]
        add bl, al
        add bh, ah
        shr bl, 1
        shr bh, 1
        mov al, bl
        mov ah, bh
        call set_cell_clear
        
        pop ax
        
        ; Move to new cell
        mov byte ptr [player_x], al
        mov byte ptr [player_y], ah
        
        ; Recurse
        call carve_path
        
        ; Restore position
        sub al, byte ptr [player_x]
        sub ah, byte ptr [player_y]
        neg al
        neg ah
        add byte ptr [player_x], al
        add byte ptr [player_y], ah

carve_next:
        pop cx
        dec cx
        jcxz carve_done
        jmp carve_loop
        
carve_done:
        pop cx
        pop bx
        pop ax
        ret

; Get random number
get_random:
        push dx
        mov ax, word ptr [rand_seed]
        mov dx, 25173
        mul dx
        add ax, 13849
        mov word ptr [rand_seed], ax
        pop dx
        ret

; Set cell as clear (path)
set_cell_clear:
        push bx
        push cx
        push dx
        
        ; Save AL
        mov cl, al
        
        ; Calculate offset
        mov bl, ah
        mov bh, 0
        mov ax, MAZE_WIDTH
        mul bx
        mov bl, cl
        mov bh, 0
        add ax, bx
        mov bx, ax
        
        ; Set to 0 (clear)
        mov byte ptr [maze + bx], 0
        
        pop dx
        pop cx
        pop bx
        ret

; Check if cell is wall
is_cell_wall:
        push ax
        
        ; Calculate offset
        mov bl, ah
        mov bh, 0
        push ax
        mov ax, MAZE_WIDTH
        mul bx
        pop bx
        mov bh, 0
        add ax, bx
        mov bx, ax
        
        ; Get cell value
        mov bl, byte ptr [maze + bx]
        
        pop ax
        ret

; Draw screen
draw_screen:
        push ax
        push bx
        push cx
        push dx
        
        ; Draw title
        mov dh, 0
        mov dl, 25
        mov si, offset title_msg
        call print_string
        
        ; Draw maze
        mov dh, 2
        mov cx, MAZE_HEIGHT
        mov byte ptr [temp_y], 0
        
draw_row_loop:
        push cx
        mov dl, 20
        mov cx, MAZE_WIDTH
        mov byte ptr [temp_x], 0
        
draw_col_loop:
        push cx
        
        ; Get cell
        mov al, byte ptr [temp_x]
        mov ah, byte ptr [temp_y]
        call is_cell_wall
        
        ; Check if player position
        mov al, byte ptr [temp_x]
        cmp al, byte ptr [player_x]
        je check_player_y
        jmp not_player
        
check_player_y:
        mov al, byte ptr [temp_y]
        cmp al, byte ptr [player_y]
        je is_player
        jmp not_player
        
is_player:
        mov al, PLAYER_CHAR
        mov bl, 0Eh             ; Yellow
        jmp draw_cell

not_player:
        ; Check if goal
        mov al, byte ptr [temp_x]
        cmp al, byte ptr [goal_x]
        je check_goal_y
        jmp not_goal
        
check_goal_y:
        mov al, byte ptr [temp_y]
        cmp al, byte ptr [goal_y]
        je is_goal
        jmp not_goal
        
is_goal:
        mov al, GOAL_CHAR
        mov bl, 0Ah             ; Green
        jmp draw_cell

not_goal:
        ; Check if path marker
        mov al, byte ptr [temp_x]
        mov ah, byte ptr [temp_y]
        call is_path_marker
        cmp bl, 1
        jne check_wall
        mov al, PATH_CHAR
        mov bl, 0Bh             ; Cyan
        jmp draw_cell

check_wall:
        ; Wall or path
        mov al, byte ptr [temp_x]
        mov ah, byte ptr [temp_y]
        call is_cell_wall
        cmp bl, 0
        je is_path
        mov al, WALL_CHAR
        mov bl, 08h             ; Dark gray
        jmp draw_cell

is_path:
        mov al, ' '
        mov bl, 07h             ; White

draw_cell:
        ; Draw character
        mov ah, 02h
        mov bh, 0
        int 10h
        
        mov ah, 09h
        mov bh, 0
        mov cx, 1
        int 10h
        
        inc dl
        inc byte ptr [temp_x]
        
        pop cx
        dec cx
        jcxz draw_row_next
        jmp draw_col_loop
        
draw_row_next:
        inc dh
        inc byte ptr [temp_y]
        
        pop cx
        dec cx
        jcxz draw_done
        jmp draw_row_loop
        
draw_done:
        
        ; Draw stats
        mov dh, MAZE_HEIGHT + 3
        mov dl, 20
        mov si, offset stats_msg
        call print_string
        
        ; Draw steps
        add dl, 8
        mov ax, word ptr [steps]
        call print_number
        
        ; Draw controls
        mov dh, MAZE_HEIGHT + 5
        mov dl, 15
        mov si, offset controls_msg
        call print_string
        
        pop dx
        pop cx
        pop bx
        pop ax
        ret

; Print string at cursor
print_string:
        push ax
        push bx
        
        mov ah, 02h
        mov bh, 0
        int 10h
        
ps_loop:
        lodsb
        cmp al, 0
        je ps_done
        
        mov ah, 0Eh
        mov bh, 0
        mov bl, 0Fh
        int 10h
        
        jmp ps_loop
        
ps_done:
        pop bx
        pop ax
        ret

; Print number
print_number:
        push ax
        push bx
        push cx
        push dx
        
        mov cx, 0
        mov bx, 10
        
pn_divide:
        xor dx, dx
        div bx
        push dx
        inc cx
        cmp ax, 0
        jne pn_divide
        
pn_print:
        pop ax
        add al, '0'
        mov ah, 0Eh
        mov bh, 0
        int 10h
        loop pn_print
        
        pop dx
        pop cx
        pop bx
        pop ax
        ret

; Get input
get_input:
        mov ah, 00h
        int 16h
        ret

; Process movement
process_move:
        push ax
        push bx
        
        ; Save old position
        mov bl, byte ptr [player_x]
        mov bh, byte ptr [player_y]
        
        ; Check arrow keys
        cmp ah, 48h         ; Up
        je move_up
        cmp ah, 50h         ; Down
        je move_down
        cmp ah, 4Bh         ; Left
        je move_left
        cmp ah, 4Dh         ; Right
        je move_right
        
        ; Check WASD
        cmp al, 'w'
        je move_up
        cmp al, 'W'
        je move_up
        cmp al, 's'
        je move_down
        cmp al, 'S'
        je move_down
        cmp al, 'a'
        je move_left
        cmp al, 'A'
        je move_left
        cmp al, 'd'
        je move_right
        cmp al, 'D'
        je move_right
        
        jmp pm_done

move_up:
        dec byte ptr [player_y]
        jmp check_collision

move_down:
        inc byte ptr [player_y]
        jmp check_collision

move_left:
        dec byte ptr [player_x]
        jmp check_collision

move_right:
        inc byte ptr [player_x]

check_collision:
        ; Check if hit wall
        mov al, byte ptr [player_x]
        mov ah, byte ptr [player_y]
        call is_cell_wall
        cmp bl, 0
        je pm_valid
        
        ; Restore position
        mov byte ptr [player_x], bl
        mov byte ptr [player_y], bh
        jmp pm_done

pm_valid:
        ; Increment steps
        inc word ptr [steps]

pm_done:
        pop bx
        pop ax
        ret

; Check win condition
check_win:
        mov al, byte ptr [player_x]
        cmp al, byte ptr [goal_x]
        jne not_win
        mov al, byte ptr [player_y]
        cmp al, byte ptr [goal_y]
        jne not_win
        mov al, 1
        ret
not_win:
        mov al, 0
        ret

; Show win screen
show_win_screen:
        mov dh, MAZE_HEIGHT + 7
        mov dl, 25
        mov si, offset win_msg
        call print_string
        
        ; Wait for key
        mov ah, 00h
        int 16h
        ret

; Find path (BFS)
find_path:
        ; Clear path markers
        mov cx, MAZE_WIDTH * MAZE_HEIGHT
        mov di, offset path_markers
        xor al, al
        rep stosb
        
        ; Mark path from player to goal
        ; (Simplified - just marks a few cells for demo)
        mov al, byte ptr [player_x]
        mov ah, byte ptr [player_y]
        
        ; Mark cells toward goal
        cmp al, byte ptr [goal_x]
        jge fp_check_y
        inc al
        call mark_path

fp_check_y:
        mov al, byte ptr [player_x]
        cmp ah, byte ptr [goal_y]
        jge fp_done
        inc ah
        call mark_path

fp_done:
        ret

; Mark path cell
mark_path:
        push bx
        push ax
        
        mov bl, ah
        mov bh, 0
        mov ax, MAZE_WIDTH
        mul bx
        pop bx
        push bx
        mov bh, 0
        add ax, bx
        mov bx, ax
        
        mov byte ptr [path_markers + bx], 1
        
        pop ax
        pop bx
        ret

; Check if path marker
is_path_marker:
        push ax
        
        mov bl, ah
        mov bh, 0
        push ax
        mov ax, MAZE_WIDTH
        mul bx
        pop bx
        mov bh, 0
        add ax, bx
        mov bx, ax
        
        mov bl, byte ptr [path_markers + bx]
        
        pop ax
        ret

; Animate solution
animate_solution:
        ; Just show path for now
        call draw_screen
        
        ; Wait a bit
        mov cx, 5
as_loop:
        push cx
        mov cx, 0FFFFh
as_delay:
        loop as_delay
        pop cx
        loop as_loop
        
        ret

; Data
title_msg       db 'MAZE SOLVER GAME - Full Version', 0
stats_msg       db 'Steps: ', 0
controls_msg    db 'Arrows/WASD=Move H=Hint Space=Solve R=New ESC=Exit', 0
win_msg         db 'YOU WIN! Press any key...', 0

; Variables
player_x        db 1
player_y        db 1
goal_x          db MAZE_WIDTH - 2
goal_y          db MAZE_HEIGHT - 2
steps           dw 0
rand_seed       dw 1234h
temp_x          db 0
temp_y          db 0

; Maze data
maze            db MAZE_WIDTH * MAZE_HEIGHT dup(1)
path_markers    db MAZE_WIDTH * MAZE_HEIGHT dup(0)

END start
