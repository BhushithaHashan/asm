section .text
global _start

_start:
	mov rax,1 ;syscallnum
	mov rdi,1 ;fd
	mov rsi,msg ;ptr to msg
	mov rdx,4 ;len
	syscall

_end:
	mov rax,60 ;syscall sysexit
	xor rdi,rdi ;xor value by value to make ret 0
	syscall



section .rodata
msg:
	db `hi\n`,0
