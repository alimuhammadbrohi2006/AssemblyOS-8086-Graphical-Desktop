; Additional applications. All code is 8086-compatible.
; Shared window buttons: X and taskbar, ESC returns to desktop.
%macro APP_FRAME 1
    RECT 16,32,296,144,46
    RECT 12,28,296,144,34
    RECT 14,30,292,18,33
    TEXT 4,3,40,%1
    RECT 288,32,16,14,41
    TEXT 4,36,40,close_text
%endmacro
%macro BUTTON 6
    RECT %1,%2,%3,%4,38
    RECT %1+1,%2+1,%3-2,%4-2,40
    TEXT %5,%1/8+1,35,%6
%endmacro
%macro COMMON_HITS 0
    dw 288,32,304,46,1
    dw 4,180,64,196,4
    dw 248,180,316,196,5
    dw 0,0,0,0,0
%endmacro

; Notepad: append-only editing, wrapping, CR/LF on Enter, maximum 240 bytes.
note_key:
    cmp al,19             ; Ctrl+S
    jne .load
    mov al,20
    jmp note_action
.load:
    cmp al,15             ; Ctrl+O
    jne .clear
    mov al,21
    jmp note_action
.clear:
    cmp al,12             ; Ctrl+L
    jne .back
    mov al,22
    jmp note_action
.back:
    cmp al,8
    je .delete
    cmp al,0
    jne .enter
    cmp ah,53h
    jne .enter
.delete:
    mov al,23
    jmp note_action
.enter:
    cmp al,13
    jne .printable
    mov bx,[note_len]
    cmp bx,238
    ja .full
    mov byte [note_buf+bx],13
    mov byte [note_buf+bx+1],10
    add word [note_len],2
    jmp .edited
.printable:
    cmp al,32
    jb .ignore
    cmp al,126
    ja .ignore
    mov bx,[note_len]
    cmp bx,240
    jae .full
    mov [note_buf+bx],al
    inc word [note_len]
.edited:
    mov word [note_status],note_edit_msg
    jmp refresh_app
.full:
    mov word [note_status],note_full_msg
    jmp refresh_app
.ignore:
    ret
note_action:
    cmp al,20
    jne .load
    call note_save
    jmp refresh_app
.load:
    cmp al,21
    jne .clear
    call note_load
    jmp refresh_app
.clear:
    cmp al,22
    jne .back
    mov word [note_len],0
    mov word [note_status],note_edit_msg
    jmp refresh_app
.back:
    cmp al,23
    jne .done
    mov bx,[note_len]
    or bx,bx
    jz .done
    dec bx
    cmp byte [note_buf+bx],10
    jne .store
    or bx,bx
    jz .store
    cmp byte [note_buf+bx-1],13
    jne .store
    dec bx
.store:
    mov [note_len],bx
    mov word [note_status],note_edit_msg
    jmp refresh_app
.done:
    ret
note_save:
    xor cx,cx
    mov dx,note_name
    mov ah,3Ch
    int 21h
    jc .fail
    mov bx,ax
    mov cx,[note_len]
    mov dx,note_buf
    mov ah,40h
    int 21h
    jc .close_fail
    cmp ax,[note_len]
    jne .close_fail
    mov ah,3Eh
    int 21h
    jc .fail
    mov word [note_status],note_saved_msg
    ret
.close_fail:
    mov ah,3Eh
    int 21h
.fail:
    mov word [note_status],note_error_msg
    ret
note_load:
    mov ax,3D00h
    mov dx,note_name
    int 21h
    jc .fail
    mov bx,ax
    mov ah,3Fh
    mov cx,241
    mov dx,note_temp
    int 21h
    jc .close_fail
    cmp ax,240
    ja .close_large
    push ax
    mov ah,3Eh
    int 21h
    pop ax
    jc .fail
    mov [note_len],ax
    mov cx,ax
    mov si,note_temp
    mov di,note_buf
    push ds
    pop es
    cld
    rep movsb
    mov word [note_status],note_loaded_msg
    ret
.close_large:
    mov ah,3Eh
    int 21h
    mov word [note_status],note_large_msg
    ret
.close_fail:
    mov ah,3Eh
    int 21h
.fail:
    mov word [note_status],note_error_msg
    ret
note_window:
    APP_FRAME note_title
    BUTTON 16,47,64,17,6,note_save_btn
    BUTTON 88,47,64,17,6,note_open_btn
    BUTTON 160,47,64,17,6,note_clear_btn
    BUTTON 232,47,68,17,6,note_del_btn
    RECT 15,65,290,88,38
    RECT 16,66,288,86,40
    ; Determine the last visible line, then render its last 10 rows.
    mov word [note_row],0
    mov byte [note_col],0
    xor bx,bx
.count:
    cmp bx,[note_len]
    jae .counted
    mov al,[note_buf+bx]
    inc bx
    call note_advance
    jmp .count
.counted:
    mov ax,[note_row]
    xor dx,dx
    cmp ax,9
    jbe .top
    sub ax,9
    mov dx,ax
.top:
    mov [note_top],dx
    mov word [note_row],0
    mov byte [note_col],0
    xor bx,bx
.render:
    cmp bx,[note_len]
    jae .cursor
    mov al,[note_buf+bx]
    inc bx
    cmp al,32
    jb .advance
    cmp al,126
    ja .advance
    mov [note_char],al
    push ax
    push bx
    call note_position
    jc .skip
    mov bl,35
    mov si,note_char
    call draw_text
.skip:
    pop bx
    pop ax
.advance:
    call note_advance
    jmp .render
.cursor:
    call note_position
    jc .status
    mov bl,36
    mov si,note_cursor
    call draw_text
.status:
    TEXT 20,2,35,[note_status]
    ret
note_advance:
    cmp al,13
    je .done
    cmp al,10
    je .newline
    inc byte [note_col]
    cmp byte [note_col],35
    jb .done
.newline:
    mov byte [note_col],0
    inc word [note_row]
.done:
    ret
note_position:
    mov ax,[note_row]
    sub ax,[note_top]
    jc .outside
    cmp ax,9
    ja .outside
    add al,9
    mov dh,al
    mov dl,[note_col]
    add dl,2
    clc
    ret
.outside:
    stc
    ret

; Fixed-file browser for the project's NOTE.TXT (not a full DOS explorer).
files_key:
    and al,0DFh
    cmp al,'O'
    jne .refresh
    mov al,20
    jmp files_action
.refresh:
    cmp al,'R'
    jne .done
    mov al,21
    jmp files_action
.done:
    ret
files_action:
    cmp al,20
    jne .refresh
    call note_load
    mov byte [screen],7
    jmp redraw
.refresh:
    jmp refresh_app
files_window:
    APP_FRAME files_title
    TEXT 7,3,35,files_location
    mov ax,3D00h
    mov dx,note_name
    int 21h
    jc .missing
    mov bx,ax
    mov ax,4202h
    xor cx,cx
    xor dx,dx
    int 21h
    jc .close_missing
    mov [file_size],ax
    mov [file_high],dx
    mov ah,3Eh
    int 21h
    jc .missing
    RECT 20,72,280,32,40
    TEXT 9,3,36,note_name
    TEXT 11,3,35,files_size_text
    cmp word [file_high],0
    jne .big
    mov ax,[file_size]
    call calc_format
    TEXT 11,16,35,calc_buffer
    jmp .buttons
.big:
    TEXT 11,16,35,files_big
    jmp .buttons
.close_missing:
    mov ah,3Eh
    int 21h
.missing:
    TEXT 10,3,41,files_missing
.buttons:
    BUTTON 24,120,128,20,16,files_open
    BUTTON 168,120,128,20,16,files_refresh
    TEXT 19,3,35,files_help
    ret

; Paint: persistent 224 x 96 canvas, mouse drag, 6 colors + eraser.
paint_key:
    cmp al,'1'
    jb .clear
    cmp al,'7'
    ja .clear
    sub al,'1'
    add al,20
    jmp paint_action
.clear:
    and al,0DFh
    cmp al,'C'
    jne .done
    mov al,27
    jmp paint_action
.done:
    ret
paint_action:
    cmp al,27
    jne .color
    push ds
    pop es
    mov di,paint_buf
    mov cx,21504
    mov al,15
    cld
    rep stosb
    mov word [paint_last_x],0FFFFh
    jmp refresh_app
.color:
    cmp al,20
    jb .done
    cmp al,26
    ja .done
    sub al,20
    xor ah,ah
    mov bx,ax
    mov al,[paint_colors+bx]
    mov [paint_color],al
    mov word [paint_last_x],0FFFFh
    jmp refresh_app
.done:
    ret
paint_window:
    APP_FRAME paint_title
    RECT 15,55,226,98,35
    mov ax,0A000h
    mov es,ax
    mov si,paint_buf
    mov di,17936        ; 56*320+16
    mov dx,96
    cld
.row:
    mov cx,224
    rep movsb
    add di,96
    dec dx
    jnz .row
    RECT 248,54,56,100,42
    RECT 252,56,20,14,0
    RECT 276,56,20,14,4
    RECT 252,74,20,14,2
    RECT 276,74,20,14,1
    RECT 252,92,20,14,14
    RECT 276,92,20,14,3
    RECT 252,110,44,14,15
    TEXT 14,32,35,paint_erase
    RECT 252,128,44,16,38
    TEXT 16,32,35,paint_clear
    RECT 248,148,56,8,35
    mov al,[paint_color]
    mov bx,250
    mov dx,150
    mov cx,52
    mov si,4
    call draw_rect
    TEXT 20,2,35,paint_help
    ret
paint_point:
    ; Save the endpoint, hide the cursor, then connect successive samples.
    cmp cx,[paint_last_x]
    jne .new
    cmp dx,[paint_last_y]
    je .done
.new:
    mov [stroke_end_x],cx
    mov [stroke_end_y],dx
    call hide_mouse
    cmp word [paint_last_x],0FFFFh
    jne .setup
    mov ax,[stroke_end_x]
    mov [paint_last_x],ax
    mov ax,[stroke_end_y]
    mov [paint_last_y],ax
.setup:
    ; Bresenham: dx=abs(x1-x0), dy=-abs(y1-y0), err=dx+dy.
    mov ax,[stroke_end_x]
    sub ax,[paint_last_x]
    mov word [stroke_sx],1
    jns .dx_ok
    neg ax
    mov word [stroke_sx],-1
.dx_ok:
    mov [stroke_dx],ax
    mov ax,[stroke_end_y]
    sub ax,[paint_last_y]
    mov word [stroke_sy],1
    jns .dy_abs
    neg ax
    mov word [stroke_sy],-1
.dy_abs:
    neg ax
    mov [stroke_dy],ax
    add ax,[stroke_dx]
    mov [stroke_err],ax
.line:
    call paint_stamp
    mov ax,[paint_last_x]
    cmp ax,[stroke_end_x]
    jne .step
    mov ax,[paint_last_y]
    cmp ax,[stroke_end_y]
    je .finish
.step:
    mov ax,[stroke_err]
    shl ax,1
    mov [stroke_e2],ax
    cmp ax,[stroke_dy]
    jl .step_y
    mov ax,[stroke_dy]
    add [stroke_err],ax
    mov ax,[stroke_sx]
    add [paint_last_x],ax
.step_y:
    mov ax,[stroke_e2]
    cmp ax,[stroke_dx]
    jg .line
    mov ax,[stroke_dx]
    add [stroke_err],ax
    mov ax,[stroke_sy]
    add [paint_last_y],ax
    jmp .line
.finish:
    call show_mouse
.done:
    ret
paint_stamp:
    ; 2x2 brush, clipped to canvas. Write both VGA and persistent buffer.
    mov word [brush_y],0
.y:
    mov word [brush_x],0
.x:
    mov cx,[paint_last_x]
    add cx,[brush_x]
    cmp cx,240
    jae .next
    mov bx,[paint_last_y]
    add bx,[brush_y]
    cmp bx,152
    jae .next
    mov ax,bx
    mov di,320
    mul di
    add ax,cx
    mov di,ax
    mov ax,0A000h
    mov es,ax
    mov al,[paint_color]
    mov [es:di],al
    mov ax,bx
    sub ax,56
    mov di,224
    mul di
    sub cx,16
    add ax,cx
    mov di,ax
    mov al,[paint_color]
    mov [paint_buf+di],al
.next:
    inc word [brush_x]
    cmp word [brush_x],2
    jb .x
    inc word [brush_y]
    cmp word [brush_y],2
    jb .y
    ret

; CPU Lab: add two 16-bit values, inspect actual arithmetic flags.
cpu_key:
    and al,0DFh
    cmp al,'A'
    jne .b
    mov al,20
    jmp cpu_action
.b:
    cmp al,'B'
    jne .x
    mov al,21
    jmp cpu_action
.x:
    cmp al,'X'
    jne .r
    mov al,22
    jmp cpu_action
.r:
    cmp al,'R'
    jne .demo
    mov al,23
    jmp cpu_action
.demo:
    cmp al,'D'
    jne .done
    mov al,24
    jmp cpu_action
.done:
    ret
cpu_action:
    cmp al,20
    jne .b
    inc word [cpu_a]
    jmp refresh_app
.b:
    cmp al,21
    jne .exec
    inc word [cpu_b]
    jmp refresh_app
.exec:
    cmp al,22
    jne .reset
    jmp refresh_app
.reset:
    cmp al,23
    jne .demo
    mov word [cpu_a],5
    mov word [cpu_b],3
    jmp refresh_app
.demo:
    mov word [cpu_a],65535
    mov word [cpu_b],1
    jmp refresh_app
cpu_window:
    APP_FRAME cpu_title
    RECT 20,52,136,48,43
    RECT 164,52,136,48,43
    TEXT 7,3,40,cpu_ax_label
    mov ax,[cpu_a]
    call calc_format
    TEXT 9,3,44,calc_buffer
    TEXT 7,21,40,cpu_bx_label
    mov ax,[cpu_b]
    call calc_format
    TEXT 9,21,44,calc_buffer
    mov ax,[cpu_a]
    mov bx,[cpu_b]
    add ax,bx
    pushf
    pop dx
    mov [cpu_flags],dx
    mov [cpu_result],ax
    TEXT 13,3,35,cpu_res_label
    mov ax,[cpu_result]
    call calc_format
    TEXT 13,21,36,calc_buffer
    ; Flags are captured immediately after ADD (before formatting).
    mov bx,[cpu_flags]
    mov byte [cpu_flag_line+3],'0'
    mov byte [cpu_flag_line+8],'0'
    mov byte [cpu_flag_line+13],'0'
    mov byte [cpu_flag_line+18],'0'
    test bx,1
    jz .zf
    mov byte [cpu_flag_line+3],'1'
.zf:
    test bx,40h
    jz .sf
    mov byte [cpu_flag_line+8],'1'
.sf:
    test bx,80h
    jz .of
    mov byte [cpu_flag_line+13],'1'
.of:
    test bx,800h
    jz .draw
    mov byte [cpu_flag_line+18],'1'
.draw:
    TEXT 15,3,35,cpu_flag_line
    mov ax,cpu_a
    mov di,cpu_mem_text+5
    call hex_four
    mov ax,cpu_b
    mov di,cpu_mem_text+12
    call hex_four
    TEXT 17,3,35,cpu_mem_text
    BUTTON 20,144,64,20,19,cpu_a_btn
    BUTTON 92,144,64,20,19,cpu_b_btn
    BUTTON 164,144,64,20,19,cpu_demo_btn
    BUTTON 236,144,64,20,19,cpu_reset_btn
    ret

; Convert a 16-bit value to four hexadecimal digits at DS:DI.
hex_four:
    mov cx,4
.next:
    rol ax,1
    rol ax,1
    rol ax,1
    rol ax,1
    mov dl,al
    and dl,0Fh
    add dl,'0'
    cmp dl,'9'
    jbe .store
    add dl,7
.store:
    mov [di],dl
    inc di
    loop .next
    ret

; Clock: DOS local time updated once a second when window is active.
clock_tick:
    mov ah,2Ch
    int 21h
    cmp dh,[clock_second]
    je .done
    call hide_mouse
    call clock_window
    call show_mouse
.done:
    ret
clock_window:
    APP_FRAME clock_title
    mov ah,2Ch
    int 21h
    mov [clock_second],dh
    mov al,ch
    mov di,clock_time
    call two_digits
    mov al,cl
    mov di,clock_time+3
    call two_digits
    mov al,dh
    mov di,clock_time+6
    call two_digits
    mov ah,2Ah
    int 21h
    mov [clock_year],cx
    mov al,dh
    mov di,clock_date+3
    call two_digits
    mov al,dl
    mov di,clock_date
    call two_digits
    mov ax,[clock_year]
    call calc_format
    mov si,calc_buffer+1
    mov di,clock_date+6
    mov cx,4
.copy:
    lodsb
    mov [di],al
    inc di
    loop .copy
    RECT 32,56,256,64,43
    TEXT 8,5,48,clock_local
    TEXT 10,16,44,clock_time
    TEXT 13,15,40,clock_date
    TEXT 16,5,35,clock_help
    RECT 112,140,96,18,36
    TEXT 18,15,40,back_text
    ret
two_digits:
    ; AL 0..99; preserve CX/DX so DOS time fields survive.
    aam
    add ax,3030h
    mov [di],ah
    mov [di+1],al
    ret

; Tic-tac-toe, local 2 players. 1..9 select cell, R resets.
game_key:
    cmp al,'1'
    jb .reset
    cmp al,'9'
    ja .reset
    sub al,'1'
    add al,20
    jmp game_action
.reset:
    and al,0DFh
    cmp al,'R'
    jne .done
    mov al,29
    jmp game_action
.done:
    ret
game_action:
    cmp al,29
    jne .play
    mov di,game_board
    push ds
    pop es
    mov cx,9
    xor al,al
    cld
    rep stosb
    mov byte [game_turn],'X'
    mov byte [game_state],0
    jmp refresh_app
.play:
    cmp byte [game_state],0
    jne .done
    cmp al,20
    jb .done
    cmp al,28
    ja .done
    sub al,20
    xor ah,ah
    mov bx,ax
    cmp byte [game_board+bx],0
    jne .done
    mov al,[game_turn]
    mov [game_board+bx],al
    mov si,game_lines
    mov cx,8
.check:
    xor bx,bx
    mov bl,[si]
    cmp al,[game_board+bx]
    jne .next
    mov bl,[si+1]
    cmp al,[game_board+bx]
    jne .next
    mov bl,[si+2]
    cmp al,[game_board+bx]
    je .win
.next:
    add si,3
    loop .check
    mov cx,9
    mov si,game_board
.empty:
    cmp byte [si],0
    je .switch
    inc si
    loop .empty
    mov byte [game_state],1
    jmp refresh_app
.win:
    mov [game_state],al
    jmp refresh_app
.switch:
    cmp al,'X'
    jne .xturn
    mov byte [game_turn],'O'
    jmp refresh_app
.xturn:
    mov byte [game_turn],'X'
    jmp refresh_app
.done:
    ret
game_window:
    APP_FRAME game_title
    RECT 24,56,44,28,40
    mov al,[game_board+0]
    or al,al
    jnz .marked0
    mov al,'1'
.marked0:
    mov [game_char],al
    mov dh,8
    mov dl,5
    call game_draw_mark
    RECT 72,56,44,28,40
    mov al,[game_board+1]
    or al,al
    jnz .marked1
    mov al,'2'
.marked1:
    mov [game_char],al
    mov dh,8
    mov dl,11
    call game_draw_mark
    RECT 120,56,44,28,40
    mov al,[game_board+2]
    or al,al
    jnz .marked2
    mov al,'3'
.marked2:
    mov [game_char],al
    mov dh,8
    mov dl,17
    call game_draw_mark
    RECT 24,88,44,28,40
    mov al,[game_board+3]
    or al,al
    jnz .marked3
    mov al,'4'
.marked3:
    mov [game_char],al
    mov dh,12
    mov dl,5
    call game_draw_mark
    RECT 72,88,44,28,40
    mov al,[game_board+4]
    or al,al
    jnz .marked4
    mov al,'5'
.marked4:
    mov [game_char],al
    mov dh,12
    mov dl,11
    call game_draw_mark
    RECT 120,88,44,28,40
    mov al,[game_board+5]
    or al,al
    jnz .marked5
    mov al,'6'
.marked5:
    mov [game_char],al
    mov dh,12
    mov dl,17
    call game_draw_mark
    RECT 24,120,44,28,40
    mov al,[game_board+6]
    or al,al
    jnz .marked6
    mov al,'7'
.marked6:
    mov [game_char],al
    mov dh,16
    mov dl,5
    call game_draw_mark
    RECT 72,120,44,28,40
    mov al,[game_board+7]
    or al,al
    jnz .marked7
    mov al,'8'
.marked7:
    mov [game_char],al
    mov dh,16
    mov dl,11
    call game_draw_mark
    RECT 120,120,44,28,40
    mov al,[game_board+8]
    or al,al
    jnz .marked8
    mov al,'9'
.marked8:
    mov [game_char],al
    mov dh,16
    mov dl,17
    call game_draw_mark

    cmp byte [game_state],0
    jne .ended
    mov al,[game_turn]
    mov [game_turn_text+6],al
    TEXT 8,23,35,game_turn_text
    jmp .controls
.ended:
    cmp byte [game_state],1
    jne .win
    TEXT 8,23,41,game_draw_text
    jmp .controls
.win:
    mov al,[game_state]
    mov [game_win_text],al
    TEXT 8,23,37,game_win_text
.controls:
    TEXT 12,23,35,game_help
    BUTTON 184,128,112,24,17,game_reset_btn
    ret

game_draw_mark:
    mov bl,39 ; empty cell number
    cmp byte [game_char],'X'
    jne .o
    mov bl,36
    jmp .draw
.o:
    cmp byte [game_char],'O'
    jne .draw
    mov bl,37
.draw:
    mov si,game_char
    call draw_text
    ret

; App hit tables
note_hits:
    dw 16,47,80,64,20
    dw 88,47,152,64,21
    dw 160,47,224,64,22
    dw 232,47,300,64,23
    COMMON_HITS
files_hits:
    dw 24,120,152,140,20
    dw 168,120,296,140,21
    COMMON_HITS
paint_hits:
    dw 252,56,272,70,20
    dw 276,56,296,70,21
    dw 252,74,272,88,22
    dw 276,74,296,88,23
    dw 252,92,272,106,24
    dw 276,92,296,106,25
    dw 252,110,296,124,26
    dw 252,128,296,144,27
    COMMON_HITS
cpu_hits:
    dw 20,144,84,164,20
    dw 92,144,156,164,21
    dw 164,144,228,164,24
    dw 236,144,300,164,23
    COMMON_HITS
game_hits:
    dw 24,56,68,84,20
    dw 72,56,116,84,21
    dw 120,56,164,84,22
    dw 24,88,68,116,23
    dw 72,88,116,116,24
    dw 120,88,164,116,25
    dw 24,120,68,148,26
    dw 72,120,116,148,27
    dw 120,120,164,148,28
    dw 184,128,296,152,29
    COMMON_HITS

note_tile db '4 NOTEPAD',0
paint_tile db '5 PAINT',0
cpu_tile db '6 CPU LAB',0
clock_tile db '7 CLOCK',0
game_tile db '8 GAME',0
files_tile db '9 FILES',0
info_desc db 'System test',0
about_desc db 'Team info',0
calc_desc db 'Quick math',0
note_desc db 'Text editor',0
paint_desc db 'Sketch pad',0
cpu_desc db 'Registers',0
clock_desc db 'Date & time',0
game_desc db 'TicTacToe',0
files_desc db 'NOTE.TXT',0
menu_note db 'Notepad',0
menu_paint db 'Paint',0
menu_cpu db 'CPU Lab',0
menu_clock db 'Clock',0
menu_game db 'Tic-Tac-Toe',0
menu_files db 'Files',0
note_title db 'NOTEPAD / NOTE.TXT',0
note_name db 'NOTE.TXT',0
note_save_btn db 'SAVE',0
note_open_btn db 'OPEN',0
note_clear_btn db 'CLEAR',0
note_del_btn db 'DEL',0
note_edit_msg db 'Ctrl+S Save | Ctrl+O Open | DEL',0
note_saved_msg db 'Saved NOTE.TXT',0
note_loaded_msg db 'Opened NOTE.TXT',0
note_error_msg db 'File error - check NOTE.TXT',0
note_full_msg db 'Buffer full (240 bytes)',0
note_large_msg db 'File too large (240 bytes max)',0
note_cursor db '_',0
note_char db 0,0
note_len dw 0
note_status dw note_edit_msg
note_row dw 0
note_col db 0
note_top dw 0
note_buf times 240 db 0
note_temp times 241 db 0
files_title db 'FILE MANAGER',0
files_location db 'Project folder / current drive',0
files_size_text db 'Bytes:',0
files_big db '>65535',0
files_missing db 'NOTE.TXT not available',0
files_open db 'OPEN NOTE',0
files_refresh db 'REFRESH',0
files_help db 'Use Notepad to create NOTE.TXT',0
file_size dw 0
file_high dw 0
paint_title db 'PAINT / VGA MEMORY',0
paint_erase db 'ERASE',0
paint_clear db 'CLEAR',0
paint_help db 'Drag mouse | 1-7 colors | C clear',0
paint_colors db 0,4,2,1,14,3,15
paint_color db 0
paint_last_x dw 0FFFFh
paint_last_y dw 0FFFFh
brush_x dw 0
brush_y dw 0
stroke_end_x dw 0
stroke_end_y dw 0
stroke_dx dw 0
stroke_dy dw 0
stroke_sx dw 0
stroke_sy dw 0
stroke_err dw 0
stroke_e2 dw 0
paint_buf times 21504 db 15
cpu_title db 'CPU LAB / ADD & FLAGS',0
cpu_ax_label db 'AX operand',0
cpu_bx_label db 'BX operand',0
cpu_res_label db 'AX result:',0
cpu_flag_line db 'CF=0 ZF=0 SF=0 OF=0',0
cpu_mem_text db 'DS:A=0000 B=0000 (offsets)',0
cpu_a_btn db 'AX+1',0
cpu_b_btn db 'BX+1',0
cpu_demo_btn db 'DEMO',0
cpu_reset_btn db 'RESET',0
cpu_a dw 5
cpu_b dw 3
cpu_flags dw 0
cpu_result dw 0
clock_title db 'DIGITAL CLOCK',0
clock_local db 'DOS TIME / 24-HOUR',0
clock_time db '00:00:00',0
clock_date db '00/00/0000',0
clock_help db 'DD/MM/YYYY | DOS INT 21h',0
clock_second db 255
clock_year dw 0
game_title db 'TIC-TAC-TOE / 2 PLAYERS',0
game_turn_text db 'Turn: X',0
game_win_text db 'X wins!',0
game_draw_text db 'Draw!',0
game_help db 'Keys 1-9',0
game_reset_btn db 'RESET (R)',0
game_char db 0,0
game_turn db 'X'
game_state db 0
game_board times 9 db 0
game_lines db 0,1,2,3,4,5,6,7,8,0,3,6,1,4,7,2,5,8,0,4,8,2,4,6
