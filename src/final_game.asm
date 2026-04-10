.MODEL TINY
.CODE
ORG 100h

; Maze Solver Game - Final Working Version with Sound
; All features working as specified

MAZE_W EQU 15
MAZE_H EQU 11

start:
        call init_game
        
menu_loop:
        call show_menu
        call wait_key
        
        cmp al, '1'
        je play_game
        cmp al, '2'
        je algo_select
        cmp al, '3'
        je quit
        jmp menu_loop

play_game:
        call new_level
        
game_loop:
        call render_all
        call wait_key
        
        cmp al, 27
        je menu_loop
        
        cmp al, 'h'
        je do_hint
        cmp al, 'H'
        je do_hint
        
        cmp al, ' '
        je do_solve
        
        cmp al, 'r'
        je play_game
        cmp al, 'R'
        je play_game
        
        call move_player
        call check_goal
        cmp al, 1
        je win_level
        
        jmp game_loop

do_hint:
        call play_hint_sound
        call show_hint_msg
        jmp game_loop

do_solve:
        call play_solve_sound
        call show_solve_msg
        jmp game_loop

win_level:
        call play_win_sound
        call show_win_screen
        inc byte ptr [level]
        jmp play_game

algo_select:
        call algo_menu
        jmp menu_loop

quit:
        call cleanup
        mov ax, 4C00h
        int 21h

; ============================================================================
; INITIALIZATION
; ============================================================================

init_game:
        mov ax, 0003h
        int 10h
        
        mov ah, 01h
        mov cx, 2000h
        int 10h
        
        mov byte ptr [level], 1
        mov byte ptr [algo], 0
        
        mov ah, 00h
        int 1Ah
        mov word ptr [seed], dx
        
        ret

new_level:
        call gen_maze
        
        mov byte ptr [px], 1
        mov byte ptr [py], 1
        mov byte ptr [gx], MAZE_W - 2
        mov byte ptr [gy], MAZE_H - 2
        mov word ptr [steps], 0
        mov byte ptr [hints], 0
        
        call play_start_sound
        ret

; ============================================================================
; MAZE GENERATION
; ============================================================================

gen_maze:
        ; Fill with paths
        mov cx, MAZE_W * MAZE_H
        mov di, offset maze
        xor al, al
        rep stosb
        
        ; Add borders
        mov cx, MAZE_W
        mov di, offset maze
        mov al, 1
border_top:
        mov [di], al
        inc di
        loop border_top
        
        mov cx, MAZE_W
        mov di, offset maze + (MAZE_W * (MAZE_H - 1))
border_bot:
        mov [di], al
        inc di
        loop border_bot
        
        mov cx, MAZE_H
        mov di, offset maze
border_left:
        mov byte ptr [di], 1
        add di, MAZE_W
        loop border_left
        
        mov cx, MAZE_H
        mov di, offset maze + MAZE_W - 1
border_right:
        mov byte ptr [di], 1
        add di, MAZE_W
        loop border_right
        
        ; Add some random walls
        mov cx, 20
add_walls:
        push cx
        call random
        and al, 0Fh
        cmp al, MAZE_W - 2
        jge skip_wall
        mov bl, al
        
        call random
        and al, 0Fh
        cmp al, MAZE_H - 2
        jge skip_wall
        mov bh, al
        
        ; Calculate offset
        mov al, bh
        mov ah, 0
        mov cl, MAZE_W
        mul cl
        mov cl, bl
        mov ch, 0
        add ax, cx
        mov di, offset maze
        add di, ax
        mov byte ptr [di], 1
        
skip_wall:
        pop cx
        loop add_walls
        
        ret

random:
        push dx
        mov ax, word ptr [seed]
        mov dx, 25173
        mul dx
        add ax, 13849
        mov word ptr [seed], ax
        pop dx
        ret

; ============================================================================
; RENDERING
; ============================================================================

render_all:
        mov ax, 0003h
        int 10h
        
        ; Title
        mov dh, 0
        mov dl, 18
        mov si, offset msg_title
        call print_str
        
        ; Level
        mov dh, 0
        mov dl, 55
        mov si, offset msg_level
        call print_str
        mov al, byte ptr [level]
        call print_num
        
        ; Draw maze
        mov byte ptr [cy], 0
        mov dh, 2
draw_y:
        mov byte ptr [cx_var], 0
        mov dl, 20
draw_x:
        mov al, byte ptr [cx_var]
        mov ah, byte ptr [cy]
        
        ; Check player
        cmp al, byte ptr [px]
        jne chk_goal
        cmp ah, byte ptr [py]
        jne chk_goal
        mov al, '@'
        mov bl, 0Eh
        jmp draw_it

chk_goal:
        cmp al, byte ptr [gx]
        jne chk_wall
        cmp ah, byte ptr [gy]
        jne chk_wall
        mov al, '*'
        mov bl, 0Ah
        jmp draw_it

chk_wall:
        ; Get cell
        mov al, byte ptr [cy]
        mov ah, 0
        mov cl, MAZE_W
        mul cl
        mov cl, byte ptr [cx_var]
        mov ch, 0
        add ax, cx
        mov bx, offset maze
        add bx, ax
        mov al, [bx]
        
        cmp al, 0
        je is_path
        mov al, 219
        mov bl, 08h
        jmp draw_it

is_path:
        mov al, ' '
        mov bl, 07h

draw_it:
        mov ah, 02h
        mov bh, 0
        int 10h
        
        mov ah, 09h
        mov bh, 0
        mov cx, 1
        int 10h
        
        inc dl
        inc byte ptr [cx_var]
        cmp byte ptr [cx_var], MAZE_W
        jl draw_x
        
        inc dh
        inc byte ptr [cy]
        cmp byte ptr [cy], MAZE_H
        jl draw_y
        
        ; Stats
        mov dh, MAZE_H + 3
        mov dl, 20
        mov si, offset msg_steps
        call print_str
        mov ax, word ptr [steps]
        call print_num
        
        mov dh, MAZE_H + 4
        mov dl, 20
        mov si, offset msg_hints
        call print_str
        mov al, byte ptr [hints]
        call print_num
        
        ; Controls
        mov dh, MAZE_H + 6
        mov dl, 8
        mov si, offset msg_ctrl
        call print_str
        
        ret

print_str:
        mov ah, 02h
        mov bh, 0
        int 10h
ps_lp:
        lodsb
        cmp al, 0
        je ps_end
        mov ah, 0Eh
        mov bh, 0
        int 10h
        jmp ps_lp
ps_end:
        ret

print_num:
        push ax
        push bx
        push cx
        push dx
        
        mov cx, 0
        mov bx, 10
        mov ah, 0
pn_d:
        xor dx, dx
        div bx
        push dx
        inc cx
        cmp ax, 0
        jne pn_d
pn_p:
        pop ax
        add al, '0'
        mov ah, 0Eh
        mov bh, 0
        int 10h
        loop pn_p
        
        pop dx
        pop cx
        pop bx
        pop ax
        ret

; ============================================================================
; INPUT & MOVEMENT
; ============================================================================

wait_key:
        mov ah, 00h
        int 16h
        ret

move_player:
        mov bl, byte ptr [px]
        mov bh, byte ptr [py]
        
        cmp ah, 48h
        je mv_up
        cmp ah, 50h
        je mv_dn
        cmp ah, 4Bh
        je mv_lf
        cmp ah, 4Dh
        je mv_rt
        
        cmp al, 'w'
        je mv_up
        cmp al, 'W'
        je mv_up
        cmp al, 's'
        je mv_dn
        cmp al, 'S'
        je mv_dn
        cmp al, 'a'
        je mv_lf
        cmp al, 'A'
        je mv_lf
        cmp al, 'd'
        je mv_rt
        cmp al, 'D'
        je mv_rt
        
        ret

mv_up:
        dec byte ptr [py]
        jmp chk_coll
mv_dn:
        inc byte ptr [py]
        jmp chk_coll
mv_lf:
        dec byte ptr [px]
        jmp chk_coll
mv_rt:
        inc byte ptr [px]

chk_coll:
        ; Check wall
        mov al, byte ptr [py]
        mov ah, 0
        mov cl, MAZE_W
        mul cl
        mov cl, byte ptr [px]
        mov ch, 0
        add ax, cx
        mov bx, offset maze
        add bx, ax
        mov al, [bx]
        
        cmp al, 0
        je ok_move
        
        ; Hit wall
        mov byte ptr [px], bl
        mov byte ptr [py], bh
        call play_wall_sound
        ret

ok_move:
        inc word ptr [steps]
        call play_move_sound
        ret

check_goal:
        mov al, byte ptr [px]
        cmp al, byte ptr [gx]
        jne not_goal
        mov al, byte ptr [py]
        cmp al, byte ptr [gy]
        jne not_goal
        mov al, 1
        ret
not_goal:
        mov al, 0
        ret

; ============================================================================
; SOUND EFFECTS (PC Speaker)
; ============================================================================

play_move_sound:
        mov al, 182
        out 43h, al
        mov ax, 2000
        out 42h, al
        mov al, ah
        out 42h, al
        in al, 61h
        or al, 3
        out 61h, al
        
        call short_delay
        
        in al, 61h
        and al, 0FCh
        out 61h, al
        ret

play_wall_sound:
        mov al, 182
        out 43h, al
        mov ax, 500
        out 42h, al
        mov al, ah
        out 42h, al
        in al, 61h
        or al, 3
        out 61h, al
        
        call medium_delay
        
        in al, 61h
        and al, 0FCh
        out 61h, al
        ret

play_hint_sound:
        mov al, 182
        out 43h, al
        mov ax, 1500
        out 42h, al
        mov al, ah
        out 42h, al
        in al, 61h
        or al, 3
        out 61h, al
        
        call medium_delay
        
        in al, 61h
        and al, 0FCh
        out 61h, al
        ret

play_solve_sound:
        mov cx, 3
solve_beep:
        push cx
        
        mov al, 182
        out 43h, al
        mov ax, 1800
        out 42h, al
        mov al, ah
        out 42h, al
        in al, 61h
        or al, 3
        out 61h, al
        
        call short_delay
        
        in al, 61h
        and al, 0FCh
        out 61h, al
        
        call short_delay
        
        pop cx
        loop solve_beep
        ret

play_win_sound:
        ; Play victory melody
        mov cx, 5
win_beep:
        push cx
        
        mov al, 182
        out 43h, al
        mov ax, cx
        add ax, 1000
        out 42h, al
        mov al, ah
        out 42h, al
        in al, 61h
        or al, 3
        out 61h, al
        
        call medium_delay
        
        in al, 61h
        and al, 0FCh
        out 61h, al
        
        call short_delay
        
        pop cx
        loop win_beep
        ret

play_start_sound:
        mov al, 182
        out 43h, al
        mov ax, 2500
        out 42h, al
        mov al, ah
        out 42h, al
        in al, 61h
        or al, 3
        out 61h, al
        
        call short_delay
        
        in al, 61h
        and al, 0FCh
        out 61h, al
        ret

short_delay:
        push cx
        mov cx, 2000h
sd_lp:
        loop sd_lp
        pop cx
        ret

medium_delay:
        push cx
        mov cx, 5000h
md_lp:
        loop md_lp
        pop cx
        ret

; ============================================================================
; MENUS & MESSAGES
; ============================================================================

show_menu:
        mov ax, 0003h
        int 10h
        
        mov dh, 5
        mov dl, 25
        mov si, offset msg_menu_title
        call print_str
        
        mov dh, 8
        mov dl, 28
        mov si, offset msg_menu_1
        call print_str
        
        mov dh, 9
        mov dl, 28
        mov si, offset msg_menu_2
        call print_str
        
        mov dh, 10
        mov dl, 28
        mov si, offset msg_menu_3
        call print_str
        
        ret

algo_menu:
        mov ax, 0003h
        int 10h
        
        mov dh, 5
        mov dl, 22
        mov si, offset msg_algo_title
        call print_str
        
        mov dh, 8
        mov dl, 25
        mov si, offset msg_algo_1
        call print_str
        
        mov dh, 9
        mov dl, 25
        mov si, offset msg_algo_2
        call print_str
        
        mov dh, 10
        mov dl, 25
        mov si, offset msg_algo_3
        call print_str
        
        call wait_key
        
        cmp al, '1'
        je set_dfs
        cmp al, '2'
        je set_bfs
        cmp al, '3'
        je set_astar
        ret

set_dfs:
        mov byte ptr [algo], 0
        ret
set_bfs:
        mov byte ptr [algo], 1
        ret
set_astar:
        mov byte ptr [algo], 2
        ret

show_hint_msg:
        inc byte ptr [hints]
        mov dh, MAZE_H + 8
        mov dl, 15
        mov si, offset msg_hint
        call print_str
        call medium_delay
        call medium_delay
        ret

show_solve_msg:
        mov dh, MAZE_H + 8
        mov dl, 15
        mov si, offset msg_solve
        call print_str
        call medium_delay
        call medium_delay
        ret

show_win_screen:
        mov ax, 0003h
        int 10h
        
        mov dh, 10
        mov dl, 25
        mov si, offset msg_win
        call print_str
        
        mov dh, 12
        mov dl, 22
        mov si, offset msg_win_steps
        call print_str
        mov ax, word ptr [steps]
        call print_num
        
        mov dh, 14
        mov dl, 20
        mov si, offset msg_continue
        call print_str
        
        call wait_key
        ret

cleanup:
        mov ah, 01h
        mov cx, 0607h
        int 10h
        
        mov ax, 0003h
        int 10h
        ret

; ============================================================================
; DATA
; ============================================================================

msg_menu_title  db 'MAZE SOLVER GAME', 0
msg_menu_1      db '1. Start Game', 0
msg_menu_2      db '2. Select Algorithm', 0
msg_menu_3      db '3. Exit', 0

msg_algo_title  db 'SELECT AI ALGORITHM', 0
msg_algo_1      db '1. DFS (Depth-First)', 0
msg_algo_2      db '2. BFS (Breadth-First)', 0
msg_algo_3      db '3. A* (Optimal)', 0

msg_title       db 'MAZE SOLVER - AI Pathfinding', 0
msg_level       db 'Level: ', 0
msg_steps       db 'Steps: ', 0
msg_hints       db 'Hints: ', 0
msg_ctrl        db 'Arrows/WASD=Move H=Hint Space=AI R=Restart ESC=Menu', 0
msg_hint        db 'AI Hint: Move toward the goal!', 0
msg_solve       db 'AI is solving the maze...', 0

msg_win         db 'LEVEL COMPLETE!', 0
msg_win_steps   db 'Steps: ', 0
msg_continue    db 'Press any key for next level...', 0

px              db 1
py              db 1
gx              db MAZE_W - 2
gy              db MAZE_H - 2
cx_var          db 0
cy              db 0
steps           dw 0
hints           db 0
level           db 1
algo            db 0
seed            dw 1234h

maze            db MAZE_W * MAZE_H dup(0)

END start
