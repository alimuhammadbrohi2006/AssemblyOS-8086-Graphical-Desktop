; AssemblyOS v1.1 - COAL desktop suite, 8086 / NASM / DOSBox
bits 16
cpu 8086
org 100h

; RECT x, y, width, height, VGA color
%macro RECT 5
    mov bx, %1
    mov dx, %2
    mov cx, %3
    mov si, %4
    mov al, %5
    call draw_rect
%endmacro

; TEXT row, column, VGA color, zero-terminated string
%macro TEXT 4
    mov dh, %1
    mov dl, %2
    mov bl, %3
    mov si, %4
    call draw_text
%endmacro

start:
    push cs
    pop ds
    cld
    mov ax, 3580h
    int 21h
    mov [old_offset], bx
    mov [old_segment], es
    mov ax, 2580h
    mov dx, int80_handler
    int 21h
    xor ah, ah
    int 80h
    mov [signature], ax
    mov ah, 1
    mov bx, 5
    mov cx, 3
    int 80h
    mov [sum_result], ax
    mov ax, 0013h
    int 10h
    call install_palette
    ; Get BIOS 8x8 font (ASCII 0..127).
    push ds
    mov ax, 1130h
    mov bh, 3
    int 10h
    pop ds
    mov [font_offset], bp
    mov [font_segment], es
    xor ax, ax
    int 33h
    or ax, ax
    jz initial_draw
    mov byte [mouse_present], 1
    mov ax, 7
    xor cx, cx
    mov dx, 639
    int 33h
    mov ax, 8
    xor cx, cx
    mov dx, 199
    int 33h
initial_draw:
    call redraw
main_loop:
    mov ah, 1
    int 16h
    jnz keyboard_ready
    jmp check_mouse
keyboard_ready:
    xor ah, ah
    int 16h
    cmp al, 27
    jne key_non_escape
    cmp byte [screen], 0
    jne key_back
    jmp exit_program
key_back:
    mov al, 1
    jmp dispatch_key
key_non_escape:
    cmp byte [screen], 6
    jne .not_calc
    call calculator_key
    jmp main_loop
.not_calc:
    cmp byte [screen], 7
    jne .not_note
    call note_key
    jmp main_loop
.not_note:
    cmp byte [screen], 8
    jne .not_paint
    call paint_key
    jmp main_loop
.not_paint:
    cmp byte [screen], 9
    jne .not_cpu
    call cpu_key
    jmp main_loop
.not_cpu:
    cmp byte [screen], 11
    jne .not_game
    call game_key
    jmp main_loop
.not_game:
    cmp byte [screen], 12
    jne .shell
    call files_key
    jmp main_loop
.shell:
    cmp al, '1'
    jb .menu
    cmp al, '9'
    ja .menu
    sub al,'1'
    xor ah,ah
    mov bx,ax
    mov al,[app_actions+bx]
    jmp dispatch_key
.menu:
    and al,0DFh
    cmp al,'S'
    jne check_mouse
    mov al,4
dispatch_key:
    call action
check_mouse:
    cmp byte [screen],10
    jne .mouse
    call clock_tick
.mouse:
    cmp byte [mouse_present],0
    jne .poll
    jmp poll_again
.poll:
    mov ax,3
    int 33h
    and bl,1
    shr cx,1
    cmp byte [screen],0
    jne .skip_hover
    call desktop_hover
.skip_hover:
    ; Paint accepts dragging, other controls require a new click.
    cmp byte [screen],8
    jne .edge
    or bl,bl
    jz .edge
    cmp cx,16
    jb .outside_paint
    cmp cx,240
    jae .outside_paint
    cmp dx,56
    jb .outside_paint
    cmp dx,152
    jae .outside_paint
    mov [last_button],bl
    call paint_point
    jmp main_loop
.outside_paint:
    mov word [paint_last_x],0FFFFh
.edge:
    cmp bl,[last_button]
    jne .changed
    jmp poll_again
.changed:
    mov [last_button],bl
    or bl,bl
    jnz .select
    mov word [paint_last_x],0FFFFh
    jmp poll_again
.select:
    xor bx,bx
    mov bl,[screen]
    shl bx,1
    mov si,[hit_tables+bx]
hit_test:
    ; Each entry: left, top, right(exclusive), bottom(exclusive), action.
    mov ax, [si+8]
    or ax, ax
    jz poll_again
    cmp cx, [si]
    jb next_hit
    cmp dx, [si+2]
    jb next_hit
    cmp cx, [si+4]
    jae next_hit
    cmp dx, [si+6]
    jae next_hit
    call action
    jmp main_loop
next_hit:
    add si, 10
    jmp hit_test
poll_again:
    jmp main_loop

action:
    ; Dispatch shell and application-specific actions.
    cmp al,20
    jae .app
    jmp shell_action
.app:
    cmp byte [screen],6
    jne .note
    jmp calculator_action
.note:
    cmp byte [screen],7
    jne .paint
    jmp note_action
.paint:
    cmp byte [screen],8
    jne .cpu
    jmp paint_action
.cpu:
    cmp byte [screen],9
    jne .game
    jmp cpu_action
.game:
    cmp byte [screen],11
    jne .files
    jmp game_action
.files:
    cmp byte [screen],12
    jne .ignore
    jmp files_action
.ignore:
    ret
shell_action:
    cmp al, 5
    jne not_exit
    jmp exit_program
not_exit:
    cmp al, 4
    jne select_screen
    cmp byte [screen], 1
    jne open_menu
    mov al, 1
    jmp select_screen
open_menu:
    mov byte [screen], 1
    jmp redraw
select_screen:
    ; screen 0 desktop, 1 menu, 2 info, 3 about, 6 calculator.
    cmp al, 1
    jne save_screen
    xor al, al
save_screen:
    mov word [paint_last_x],0FFFFh
    mov [screen], al
    jmp redraw

exit_program:
    call hide_mouse
    mov ax, 3
    int 10h
    push ds
    mov dx, [old_offset]
    mov ax, [old_segment]
    mov ds, ax
    mov ax, 2580h
    int 21h
    pop ds
    int 20h

hide_mouse:
    cmp byte [mouse_present], 0
    je hide_done
    cmp byte [mouse_visible], 0
    je hide_done
    mov ax, 2
    int 33h
    mov byte [mouse_visible], 0
hide_done:
    ret
show_mouse:
    cmp byte [mouse_present], 0
    je show_done
    cmp byte [mouse_visible], 1
    je show_done
    mov ax, 1
    int 33h
    mov byte [mouse_visible], 1
show_done:
    ret
redraw:
    mov word [hover_current],0
    call hide_mouse
    call desktop
    call draw_active_window
    call show_mouse
    ret
refresh_app:
    ; App-only refresh: preserve the desktop, taskbar and mouse state.
    call hide_mouse
    call draw_active_window
    call show_mouse
    ret
draw_active_window:
    xor bx,bx
    mov bl,[screen]
    shl bx,1
    call word [draw_tables+bx]
    ret
no_window:
    ret

int80_handler:
    ; AH = service; BX = left operand; CX = right operand.
    ; AX = unsigned result, DX = 0 success / 1 range / 2 divide by zero.
    cmp ah, 0
    je service_signature
    cmp ah, 1
    je service_add
    cmp ah, 2
    je service_subtract
    cmp ah, 3
    je service_multiply
    cmp ah, 4
    je service_divide
    mov ax, 0FFFFh
    mov dx, 3
    iret
service_signature:
    mov ax, 0A501h
    xor dx, dx
    iret
service_add:
    mov ax, bx
    add ax, cx
    jc service_range
    xor dx, dx
    iret
service_subtract:
    mov ax, bx
    sub ax, cx
    jc service_range
    xor dx, dx
    iret
service_multiply:
    mov ax, bx
    mul cx              ; DX:AX = product
    or dx, dx
    jnz service_range
    iret
service_divide:
    or cx, cx
    jz service_zero
    mov ax, bx
    xor dx, dx
    div cx              ; AX = quotient, DX = remainder
    xor dx, dx          ; status; integer quotient only
    iret
service_range:
    xor ax, ax
    mov dx, 1
    iret
service_zero:
    xor ax, ax
    mov dx, 2
    iret


; Theme palette is separate from the standard 0..15 paint colors.
install_palette:
    push ax
    push bx
    push cx
    push dx
    push es
    push ds
    push ds
    pop es
    mov ax,1012h
    mov bx,32
    mov cx,17
    mov dx,theme_palette
    int 10h
    pop ds
    pop es
    pop dx
    pop cx
    pop bx
    pop ax
    ret

theme_palette db 5,9,15, 3,6,10, 59,61,63, 5,10,16, 9,25,51, 2,31,30, 45,50,55, 20,26,32, 63,63,63, 46,12,17, 55,59,62, 4,11,16, 25,57,41, 63,53,53, 3,7,12, 63,56,40, 50,56,63

; Mouse hover feedback for the nine desktop cards, without redrawing the screen.
; CX/DX = mouse position in pixels. Preserve the original mouse state.
desktop_hover:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    mov si,desktop_hits
    mov di,9
.find:
    cmp cx,[si]
    jb .next
    cmp dx,[si+2]
    jb .next
    cmp cx,[si+4]
    jae .next
    cmp dx,[si+6]
    jb .found
.next:
    add si,10
    dec di
    jnz .find
    xor si,si
.found:
    cmp si,[hover_current]
    je .done
    mov [hover_target],si
    call hide_mouse
    mov si,[hover_current]
    or si,si
    jz .new
    mov al,34
    call hover_border
.new:
    mov si,[hover_target]
    mov [hover_current],si
    or si,si
    jz .show
    mov al,36
    call hover_border
.show:
    call show_mouse
.done:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
hover_border:
    ; SI points to a hit-table entry; AL is the border color.
    mov bx,[si]
    add bx,4
    mov dx,[si+2]
    inc dx
    push si
    mov cx,94
    mov si,1
    call draw_rect
    add dx,39
    call draw_rect
    pop si
    ret

; ---------------- Desktop and windows ----------------
desktop:
    ; A compact 320x200 workspace: dark header, light cards, clear taskbar.
    RECT 0,0,320,200,32
    RECT 0,0,320,25,33
    RECT 0,24,320,1,37
    TEXT 1,1,40,title_text
    TEXT 1,32,44,version_text
    TEXT 2,1,48,subtitle_text
    TEXT 2,28,48,header_tag
    ; 3x3 tile grid. Numbers are keyboard shortcuts, not decoration.
%macro TILE 6
    RECT %1+2,%2+2,100,42,46
    RECT %1,%2,100,42,34
    RECT %1,%2,3,42,%6
    RECT %1+6,%2+4,88,15,42
    TEXT %3,%4,35,%5
%endmacro
    TILE 6,28,4,2,info_tile,36
    TILE 110,28,4,15,about_tile,37
    TILE 214,28,4,28,calc_tile,36
    TILE 6,76,10,2,note_tile,37
    TILE 110,76,10,15,paint_tile,36
    TILE 214,76,10,28,cpu_tile,37
    TILE 6,124,16,2,clock_tile,36
    TILE 110,124,16,15,game_tile,37
    TILE 214,124,16,28,files_tile,36
    TEXT 6,2,39,info_desc
    TEXT 6,15,39,about_desc
    TEXT 6,28,39,calc_desc
    TEXT 12,2,39,note_desc
    TEXT 12,15,39,paint_desc
    TEXT 12,28,39,cpu_desc
    TEXT 18,2,39,clock_desc
    TEXT 18,15,39,game_desc
    TEXT 18,28,39,files_desc
    ; Small accent rule at bottom of each tile.
    RECT 16,64,80,2,38
    RECT 120,64,80,2,38
    RECT 224,64,80,2,38
    RECT 16,112,80,2,38
    RECT 120,112,80,2,38
    RECT 224,112,80,2,38
    RECT 16,160,80,2,38
    RECT 120,160,80,2,38
    RECT 224,160,80,2,38
    RECT 0,176,320,24,33
    RECT 0,176,320,1,37
    RECT 4,180,60,16,36
    TEXT 23,1,40,start_text
    TEXT 23,9,48,desktop_text
    RECT 248,180,68,16,41
    TEXT 23,32,40,exit_text
    ret
start_menu:
    RECT 8,26,304,150,46
    RECT 4,24,304,150,38
    RECT 6,26,300,18,36
    TEXT 4,2,40,menu_title
%macro MENU_ITEM 4
    RECT %1,%2,144,20,34
    TEXT %3,%1/8+1,35,%4
%endmacro
    MENU_ITEM 8,48,7,menu_info
    MENU_ITEM 156,48,7,menu_about
    MENU_ITEM 8,72,10,menu_calc
    MENU_ITEM 156,72,10,menu_note
    MENU_ITEM 8,96,13,menu_paint
    MENU_ITEM 156,96,13,menu_cpu
    MENU_ITEM 8,120,16,menu_clock
    MENU_ITEM 156,120,16,menu_game
    MENU_ITEM 8,144,19,menu_files
    MENU_ITEM 156,144,19,menu_exit
    ret
window_frame:
    RECT 16,32,296,136,46
    RECT 12,28,296,136,40
    RECT 14,30,292,18,33
    RECT 288,32,16,14,41
    TEXT 4,36,40,close_text
    RECT 112,140,96,18,36
    TEXT 18,15,40,back_text
    ret
system_info:
    call window_frame
    TEXT 4,3,40,info_title
    TEXT 7,3,35,cpu_text
    TEXT 9,3,35,mode_text
    TEXT 11,3,35,env_text
    RECT 224,102,72,12,42
    TEXT 13,3,35,custom_text
    cmp word [signature],0A501h
    jne sig_fail
    TEXT 13,29,37,pass_text
    jmp show_sum
sig_fail:
    TEXT 13,29,41,fail_text
show_sum:
    RECT 224,118,72,12,42
    TEXT 15,3,35,sum_text
    cmp word [sum_result],8
    jne sum_fail
    TEXT 15,29,37,sum_pass_text
    ret
sum_fail:
    TEXT 15,29,41,fail_text
    ret
about_window:
    call window_frame
    TEXT 4,3,40,about_title
    RECT 20,50,280,20,42
    TEXT 7,3,35,about1
    TEXT 10,3,39,about2
    TEXT 11,3,35,about3
    TEXT 12,3,35,about4
    TEXT 13,3,39,about5
    TEXT 14,3,35,about6
    TEXT 16,3,37,about7
    ret

; ---------------- Graphical calculator ----------------
; Actions 20..29 = digits, 30..33 = + - * /, 34 = equals, 35 = clear.
calculator_key:
    cmp al, '0'
    jb .operator
    cmp al, '9'
    ja .operator
    sub al, '0'
    add al, 20
    jmp calculator_action
.operator:
    cmp al, '+'
    jne .minus
    mov al, 30
    jmp calculator_action
.minus:
    cmp al, '-'
    jne .times
    mov al, 31
    jmp calculator_action
.times:
    cmp al, '*'
    jne .divide
    mov al, 32
    jmp calculator_action
.divide:
    cmp al, '/'
    jne .equals
    mov al, 33
    jmp calculator_action
.equals:
    cmp al, '='
    je .equal_key
    cmp al, 13
    jne .clear_key
.equal_key:
    mov al, 34
    jmp calculator_action
.clear_key:
    cmp al,8
    je .delete
    cmp al,0
    jne .check_clear
    cmp ah,53h
    jne .check_clear
.delete:
    mov al,36
    jmp calculator_action
.check_clear:
    cmp al, 'c'
    je .clear
    cmp al, 'C'
    jne .ignore
.clear:
    mov al, 35
    jmp calculator_action
.ignore:
    ret

calculator_action:
    cmp al,36
    jne .check_clear
    call calc_backspace
    jmp calc_refresh
.check_clear:
    cmp al, 35
    jne .not_clear
    call calc_reset
    jmp calc_refresh
.not_clear:
    cmp al, 30
    jae .non_digit
    call calc_digit
    jmp calc_refresh
.non_digit:
    cmp byte [calc_error],4
    jne .check_error
    mov byte [calc_error],0
.check_error:
    cmp byte [calc_error], 0
    jne .done
    cmp al, 34
    jne .operator
    cmp byte [calc_op], 0
    je .done
    cmp byte [calc_new], 0
    jne .done
    call calc_compute
    jmp calc_refresh
.operator:
    sub al, 29          ; map to INT 80h service 1..4
    push ax
    cmp byte [calc_op], 0
    je .store_op
    cmp byte [calc_new], 0
    jne .store_op
    call calc_compute   ; immediate execution, left to right
.store_op:
    pop ax
    cmp byte [calc_error], 0
    jne .refresh
    mov [calc_op], al
    mov ax, [calc_value]
    mov [calc_left], ax
    mov byte [calc_new], 1
.refresh:
    jmp calc_refresh
.done:
    ret

calc_reset:
    mov word [calc_value], 0
    mov word [calc_left], 0
    mov byte [calc_op], 0
    mov byte [calc_new], 1
    mov byte [calc_error], 0
    ret

calc_digit:
    sub al, 20
    xor ah, ah
    mov si, ax
    cmp byte [calc_error], 4
    jne .other_error
    mov byte [calc_error],0
    jmp .entry
.other_error:
    cmp byte [calc_error], 0
    je .entry
    call calc_reset
.entry:
    cmp byte [calc_new], 0
    je .append
    mov word [calc_value], 0
    mov byte [calc_new], 0
.append:
    mov ax, [calc_value]
    mov bx, 10
    mul bx
    or dx, dx
    jnz .range
    add ax, si
    jc .range
    mov [calc_value], ax
    ret
.range:
    mov byte [calc_error],4 ; reject digit, preserve previous input
    ret

calc_backspace:
    cmp byte [calc_error],4
    jne .other
    mov byte [calc_error],0
    jmp .edit ; dismiss warning and delete the last visible digit
.other:
    cmp byte [calc_error],0
    je .edit
    jmp calc_reset
.edit:
    cmp byte [calc_new],0
    je .remove
    cmp byte [calc_op],0
    jne .done ; waiting for right operand; keep left operand intact
    mov byte [calc_new],0
.remove:
    mov ax,[calc_value]
    xor dx,dx
    mov bx,10
    div bx
    mov [calc_value],ax
.done:
    ret

calc_compute:
    mov ah, [calc_op]
    mov bx, [calc_left]
    mov cx, [calc_value]
    int 80h
    or dx, dx
    jnz calc_set_error
    mov [calc_value], ax
    mov byte [calc_op], 0
    mov byte [calc_new], 1
    ret
calc_set_error:
    mov [calc_error], dl
    mov byte [calc_op], 0
    mov byte [calc_new], 1
    mov word [calc_value], 0
    ret

calc_refresh:
    call hide_mouse
    call calculator_display
    call show_mouse
    ret

calculator_window:
    RECT 16,32,296,144,46
    RECT 12,28,296,144,34
    RECT 14,30,292,18,33
    TEXT 4,3,40,calc_title
    RECT 224,32,56,14,37
    TEXT 4,29,40,calc_back_text
    RECT 288,32,16,14,41
    TEXT 4,36,40,close_text
    call calculator_display
    RECT 22,82,64,18,38
    RECT 20,80,64,18,40
    TEXT 11,6,35,btn_0
    RECT 92,82,64,18,38
    RECT 90,80,64,18,40
    TEXT 11,15,35,btn_1
    RECT 162,82,64,18,38
    RECT 160,80,64,18,40
    TEXT 11,24,35,btn_2
    RECT 232,82,64,18,38
    RECT 230,80,64,18,37
    TEXT 11,32,40,btn_3
    RECT 22,106,64,18,38
    RECT 20,104,64,18,40
    TEXT 14,6,35,btn_4
    RECT 92,106,64,18,38
    RECT 90,104,64,18,40
    TEXT 14,15,35,btn_5
    RECT 162,106,64,18,38
    RECT 160,104,64,18,40
    TEXT 14,24,35,btn_6
    RECT 232,106,64,18,38
    RECT 230,104,64,18,37
    TEXT 14,32,40,btn_7
    RECT 22,130,64,18,38
    RECT 20,128,64,18,40
    TEXT 17,6,35,btn_8
    RECT 92,130,64,18,38
    RECT 90,128,64,18,40
    TEXT 17,15,35,btn_9
    RECT 162,130,64,18,38
    RECT 160,128,64,18,40
    TEXT 17,24,35,btn_10
    RECT 232,130,64,18,38
    RECT 230,128,64,18,37
    TEXT 17,32,40,btn_11
    RECT 22,154,64,18,38
    RECT 20,152,64,18,41
    TEXT 20,6,40,btn_12
    RECT 92,154,64,18,38
    RECT 90,152,64,18,40
    TEXT 20,15,35,btn_13
    RECT 162,154,64,18,38
    RECT 160,152,64,18,36
    TEXT 20,24,40,btn_14
    RECT 232,154,64,18,38
    RECT 230,152,64,18,37
    TEXT 20,32,40,btn_15
    ret

calculator_display:
    RECT 20,50,280,24,43
    cmp byte [calc_error], 0
    je .normal
    cmp byte [calc_error],4
    je .input_range
    cmp byte [calc_error], 2
    je .zero
    TEXT 7,3,45,calc_range_text
    ret
.zero:
    TEXT 7,3,45,calc_zero_text
    ret
.input_range:
    TEXT 7,3,45,calc_input_text
    mov ax,[calc_value]
    call calc_format
    TEXT 7,31,44,calc_buffer
    ret
.normal:
    mov ax, [calc_value]
    call calc_format
    TEXT 7,31,44,calc_buffer
    cmp byte [calc_op], 0
    jne .pending
    TEXT 7,3,44,calc_ready_text
    ret
.pending:
    xor bx,bx
    mov bl, [calc_op]
    mov al, [op_chars+bx]
    mov [calc_pending_text+4], al
    TEXT 7,3,44,calc_pending_text
    ret

; Convert AX to five right-aligned ASCII decimal digits (leading spaces).
calc_format:
    mov di, calc_buffer
    mov cx, 5
.fill:
    mov byte [di], ' '
    inc di
    loop .fill
    dec di
    mov bx, 10
.digit:
    xor dx, dx
    div bx
    add dl, '0'
    mov [di], dl
    dec di
    or ax, ax
    jnz .digit
    ret

draw_rect:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    push es
    cmp bx,320
    jae rect_done
    cmp dx,200
    jae rect_done
    or cx,cx
    jz rect_done
    or si,si
    jz rect_done
    mov bp,320
    sub bp,bx
    cmp cx,bp
    jbe .width_ok
    mov cx,bp
.width_ok:
    mov bp,200
    sub bp,dx
    cmp si,bp
    jbe .height_ok
    mov si,bp
.height_ok:
    push ax             ; preserve color while calculating offset
    mov ax, 0A000h
    mov es, ax
    mov ax, dx
    mov bp, 320
    mul bp              ; DX:AX = y * 320
    add ax, bx
    mov di, ax          ; screen offset = y * 320 + x
    mov bp, cx          ; store rectangle width
    mov bx, 320
    sub bx, bp          ; bytes to skip after each row
    pop ax              ; AL = rectangle color
    cld
rect_row:
    mov cx, bp
    rep stosb           ; draw one row directly to VGA memory
    add di, bx
    dec si
    jnz rect_row
rect_done:
    pop es
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret


; Draw transparent 8x8 text directly into VGA RAM.
; DH=row, DL=column, BL=color, DS:SI=ASCII NUL-terminated text.
draw_text:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    push es
    mov [text_color],bl
    cmp dh,25
    jae text_end
    cmp dl,40
    jae text_end
    mov al,40
    sub al,dl
    mov [text_remaining],al
    xor ax,ax
    mov al,dh
    mov di,dx
    mov bx,2560         ; 8 * 320
    mul bx              ; DX:AX = row * 2560
    mov dx,di           ; restore original column
    xor dh,dh
    shl dx,1
    shl dx,1
    shl dx,1
    add ax,dx
    mov di,ax
    mov ax,0A000h
    mov es,ax
    cld
text_next:
    lodsb
    or al,al
    jz text_end
    and al,7Fh
    xor ah,ah
    shl ax,1
    shl ax,1
    shl ax,1
    add ax,[font_offset]
    push si
    push di
    push ds
    mov si,ax
    mov ax,[font_segment]
    mov ds,ax
    mov cx,8
font_row:
    lodsb
    mov ah,al
    mov al,[cs:text_color]
    mov bx,8
font_pixel:
    shl ah,1
    jnc font_skip
    mov [es:di],al
font_skip:
    inc di
    dec bx
    jnz font_pixel
    add di,312
    loop font_row
    pop ds
    pop di
    pop si
    add di,8
    dec byte [text_remaining]
    jnz text_next
text_end:
    pop es
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; ---------------- Data ----------------
old_offset dw 0
old_segment dw 0
signature dw 0
sum_result dw 0
font_offset dw 0
font_segment dw 0
text_color db 0
text_remaining db 0
mouse_present db 0
mouse_visible db 0
last_button db 0
screen db 0
hover_current dw 0
hover_target dw 0

app_actions db 2,3,6,7,8,9,10,11,12
hit_tables dw desktop_hits,menu_hits,window_hits,window_hits,window_hits,window_hits,calculator_hits,note_hits,paint_hits,cpu_hits,window_hits,game_hits,files_hits
draw_tables dw no_window,start_menu,system_info,about_window,no_window,no_window,calculator_window,note_window,paint_window,cpu_window,clock_window,game_window,files_window
desktop_hits:
    dw 6,28,106,70,2
    dw 110,28,210,70,3
    dw 214,28,314,70,6
    dw 6,76,106,118,7
    dw 110,76,210,118,8
    dw 214,76,314,118,9
    dw 6,124,106,166,10
    dw 110,124,210,166,11
    dw 214,124,314,166,12
    dw 4,180,64,196,4
    dw 248,180,316,196,5
    dw 0,0,0,0,0
menu_hits:
    dw 8,48,152,68,2
    dw 156,48,300,68,3
    dw 8,72,152,92,6
    dw 156,72,300,92,7
    dw 8,96,152,116,8
    dw 156,96,300,116,9
    dw 8,120,152,140,10
    dw 156,120,300,140,11
    dw 8,144,152,164,12
    dw 156,144,300,164,5
    dw 0,0,320,200,1
    dw 0,0,0,0,0
calculator_hits:
    dw 224,32,280,46,36
    dw 288,32,304,46,1
    dw 20,80,84,98,27
    dw 90,80,154,98,28
    dw 160,80,224,98,29
    dw 230,80,294,98,33
    dw 20,104,84,122,24
    dw 90,104,154,122,25
    dw 160,104,224,122,26
    dw 230,104,294,122,32
    dw 20,128,84,146,21
    dw 90,128,154,146,22
    dw 160,128,224,146,23
    dw 230,128,294,146,31
    dw 20,152,84,170,35
    dw 90,152,154,170,20
    dw 160,152,224,170,34
    dw 230,152,294,170,30
    dw 4,180,64,196,4
    dw 248,180,316,196,5
    dw 0,0,0,0,0
window_hits:
    dw 288,32,304,46,1
    dw 112,140,208,158,1
    dw 4,180,64,196,4
    dw 248,180,316,196,5
    dw 0,0,0,0,0

title_text db 'AssemblyOS',0
version_text db 'v1.1',0
subtitle_text db 'COAL PROJECT / DESKTOP',0
header_tag db '8086 / VGA',0
info_tile db '1 SYS INFO',0
about_symbol db 'i',0
about_tile db '2 ABOUT',0
welcome_title db 'Welcome to AssemblyOS',0
welcome1 db '16-bit graphical desktop',0
welcome2 db 'Click an icon to open.',0
welcome3 db 'Keys: 1 / 2 / 3 / S',0
welcome4 db 'ESC: Back or exit',0
welcome5 db 'COAL Semester Project',0
start_text db 'START',0
desktop_text db '1-9 Apps | ESC Back',0
exit_text db 'EXIT',0
menu_title db 'Applications',0
menu_info db 'System Info',0
menu_about db 'About',0
menu_exit db 'Exit to DOS',0
close_text db 'X',0
back_text db 'BACK',0
info_title db 'SYSTEM INFORMATION',0
cpu_text db 'Target: 8086 / 16-bit',0
mode_text db 'VGA: 320x200 / 256 colors',0
env_text db 'Environment: DOSBox',0
custom_text db 'INT 80h signature:',0
sum_text db 'INT 80h: 5 + 3 =',0
pass_text db 'PASS',0
fail_text db 'FAIL',0
sum_pass_text db '8 PASS',0
about_title db 'ABOUT ASSEMBLYOS',0
about1 db 'COAL | SEMESTER PROJECT',0
about2 db 'PROJECT MEMBERS',0
about3 db 'Ali Muhammad       24F-AI-203',0
about4 db 'Muhammd Gulab      24F-AI-204',0
about5 db 'INSTRUCTOR',0
about6 db 'Muhammad Imran',0
about7 db '8086 / NASM / DOSBox / INT 80h',0

; Calculator state and text.
calc_value dw 0
calc_left dw 0
calc_op db 0
calc_new db 1
calc_error db 0
calc_buffer db '     ',0
op_chars db ' +-*/'
calc_pending_text db 'OP:  ',0
calc_ready_text db 'READY | 0-65535',0
calc_range_text db 'RANGE ERROR - PRESS C',0
calc_zero_text db 'DIVIDE BY ZERO - PRESS C',0
calc_title db 'CALCULATOR',0
calc_back_text db 'DEL',0
calc_input_text db 'MAX 65535 | DEL',0
calc_symbol db '+',0
calc_tile db '3 CALC',0
menu_calc db 'Calculator',0
btn_0 db '7',0
btn_1 db '8',0
btn_2 db '9',0
btn_3 db '/',0
btn_4 db '4',0
btn_5 db '5',0
btn_6 db '6',0
btn_7 db '*',0
btn_8 db '1',0
btn_9 db '2',0
btn_10 db '3',0
btn_11 db '-',0
btn_12 db 'C',0
btn_13 db '0',0
btn_14 db '=',0
btn_15 db '+',0

%include "apps.inc"
