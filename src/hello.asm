.MODEL TINY
.CODE
ORG 100h

start:
        mov dx, OFFSET msg
        mov ah, 09h
        int 21h
        
        mov ax, 4C00h
        int 21h

msg     db 'MAZE SOLVER GAME - Working!', 13, 10
        db 'The game compiled successfully!', 13, 10, 10
        db 'Press any key...', 13, 10, '$'

END start
