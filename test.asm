
bits 16
cpu 8086
org 100h

mov ah, 09h
mov dx, message
int 21h

int 20h

message db 'AssemblyOS Setup Successful!', 13, 10, '$'
