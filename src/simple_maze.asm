; Ultra-simple maze game for DOS
; Pure COM format

.MODEL TINY
.CODE
        ORG 100h

start:
        ; Clear screen and set video mode
        mov ax, 0003h
        int 10h
        
        ; Print title
        mov dx, title
        mov ah, 09h
        int 21h
        
        ; Print maze
        mov dx, maze1
        mov ah, 09h
        int 21h
        
        mov dx, maze2
        mov ah, 09h
        int 21h
        
        mov dx, maze3
        mov ah, 09h
        int 21h
        
        mov dx, maze4
        mov ah, 09h
        int 21h
        
        mov dx, maze5
        mov ah, 09h
        int 21h
        
        ; Print instructions
        mov dx, instructions
        mov ah, 09h
        int 21h
        
        ; Wait for key
        mov ah, 00h
        int 16h
        
        ; Exit
        mov ax, 4C00h
        int 21h

title:          db 13, 10, '    MAZE SOLVER GAME - DEMO', 13, 10, 10, '$'
maze1:          db '    ####################', 13, 10, '$'
maze2:          db '    # @              * #', 13, 10, '$'
maze3:          db '    # #### ##### #### #', 13, 10, '$'
maze4:          db '    #                 #', 13, 10, '$'
maze5:          db '    ####################', 13, 10, 10, '$'
instructions:   db '    This is a demo maze!', 13, 10
                db '    @ = Player    * = Goal', 13, 10, 10
                db '    Press any key to exit...', 13, 10, '$'

END start
