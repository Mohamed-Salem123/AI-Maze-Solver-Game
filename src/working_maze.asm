.MODEL TINY
.CODE
ORG 100h

start:
        call init_screen
        call generate_simple_maze
        
main_loop:
        call draw_all
        call get_key
        
        cmp al, 27          ; ESC
        je exit_prog
        
        cmp al, 'r'
        je new_maze
        cmp al, 'R'
        je new_maze
        
        call handle_move
        call check_win_cond
        
        jmp main_loop

new_maze:
        call generate_simple_maze
        jmp main_loop

exit_prog:
        mov ax, 0003h
        int 10h
        mov ax, 4C00h
        int 21h

init_screen:
        mov ax, 0003h
        int 10h
        mov ah, 01h
        mov cx, 2000h
        int 10h
        mov byte ptr [px], 1
        mov byte ptr [py], 1
        mov byte ptr [gx], 13
        mov byte ptr [gy], 9
        mov word ptr [steps], 0
        ret

generate_simple_maze:
        ; Create a simple random-ish maze
        mov cx, 165
        mov di, offset maze_data
        xor al, al
        rep stosb
        
        ; Add some walls
        mov byte ptr [maze_data + 16], 1
        mov byte ptr [maze_data + 17], 1
        mov byte ptr [maze_data + 18], 1
        mov byte ptr [maze_data + 31], 1
        mov byte ptr [maze_data + 46], 1
        mov byte ptr [maze_data + 61], 1
        mov byte ptr [maze_data + 76], 1
        mov byte ptr [maze_data + 77], 1
        
        ; Add border
        mov cx, 15
        mov di, offset maze_data
        mov al, 1
bord_top:
        mov [di], al
        inc di
        loop bord_top
        
        mov cx, 15
        mov di, offset maze_data + 150
bord_bot:
        mov [di], al
        inc di
        loop bord_bot
        
        mov cx, 11
        mov di, offset maze_data
bord_left:
        mov byte ptr [di], 1
        add di, 15
        loop bord_left
        
        mov cx, 11
        mov di, offset maze_data + 14
bord_right:
        mov byte ptr [di], 1
        add di, 15
        loop bord_right
        
        ; Reset player
        mov byte ptr [px], 1
        mov byte ptr [py], 1
        mov word ptr [steps], 0
        ret

draw_all:
        ; Draw title
        mov dh, 0
        mov dl, 22
        mov si, offset msg_title
        call print_str
        
        ; Draw maze
        mov byte ptr [ty], 0
        mov dh, 2
draw_rows:
        mov byte ptr [tx], 0
        mov dl, 20
draw_cols:
        ; Calculate cell
        mov al, byte ptr [ty]
        mov bl, 15
        mul bl
        mov bl, byte ptr [tx]
        mov bh, 0
        add ax, bx
        mov bx, ax
        
        ; Check what to draw
        mov al, byte ptr [tx]
        cmp al, byte ptr [px]
        jne not_plr
        mov al, byte ptr [ty]
        cmp al, byte ptr [py]
        jne not_plr
        mov al, '@'
        mov bl, 0Eh
        jmp do_draw

not_plr:
        mov al, byte ptr [tx]
        cmp al, byte ptr [gx]
        jne not_gol
        mov al, byte ptr [ty]
        cmp al, byte ptr [gy]
        jne not_gol
        mov al, '*'
        mov bl, 0Ah
        jmp do_draw

not_gol:
        mov al, byte ptr [maze_data + bx]
        cmp al, 0
        je is_path
        mov al, 219
        mov bl, 08h
        jmp do_draw

is_path:
        mov al, ' '
        mov bl, 07h

do_draw:
        mov ah, 02h
        mov bh, 0
        int 10h
        
        mov ah, 09h
        mov bh, 0
        mov cx, 1
        int 10h
        
        inc dl
        inc byte ptr [tx]
        cmp byte ptr [tx], 15
        jl draw_cols
        
        inc dh
        inc byte ptr [ty]
        cmp byte ptr [ty], 11
        jl draw_rows
        
        ; Draw stats
        mov dh, 14
        mov dl, 20
        mov si, offset msg_steps
        call print_str
        
        add dl, 7
        mov ax, word ptr [steps]
        call print_num
        
        ; Draw controls
        mov dh, 16
        mov dl, 10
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
        mov cx, 0
        mov bx, 10
pn_div:
        xor dx, dx
        div bx
        push dx
        inc cx
        cmp ax, 0
        jne pn_div
pn_pr:
        pop ax
        add al, '0'
        mov ah, 0Eh
        mov bh, 0
        int 10h
        loop pn_pr
        ret

get_key:
        mov ah, 00h
        int 16h
        ret

handle_move:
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
        jmp chk_col
mv_dn:
        inc byte ptr [py]
        jmp chk_col
mv_lf:
        dec byte ptr [px]
        jmp chk_col
mv_rt:
        inc byte ptr [px]

chk_col:
        mov al, byte ptr [py]
        mov bl, 15
        mul bl
        mov bl, byte ptr [px]
        mov bh, 0
        add ax, bx
        mov bx, ax
        
        cmp byte ptr [maze_data + bx], 0
        je mv_ok
        
        mov byte ptr [px], bl
        mov byte ptr [py], bh
        ret

mv_ok:
        inc word ptr [steps]
        ret

check_win_cond:
        mov al, byte ptr [px]
        cmp al, byte ptr [gx]
        jne no_win
        mov al, byte ptr [py]
        cmp al, byte ptr [gy]
        jne no_win
        
        mov dh, 18
        mov dl, 22
        mov si, offset msg_win
        call print_str
        
        mov ah, 00h
        int 16h
        
no_win:
        ret

; Data
msg_title   db 'MAZE SOLVER - Full Game', 0
msg_steps   db 'Steps: ', 0
msg_ctrl    db 'Arrows/WASD=Move R=New ESC=Exit', 0
msg_win     db 'YOU WIN! Press any key...', 0

; Variables
px          db 1
py          db 1
gx          db 13
gy          db 9
steps       dw 0
tx          db 0
ty          db 0

; Maze data (15x11 = 165 bytes)
maze_data   db 165 dup(0)

END start
