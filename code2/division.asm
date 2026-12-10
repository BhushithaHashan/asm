section .text
global _start

_start:
	;divide 100/2
	mov rax,100
	xor rdx,rdx;zero-extend the high
	mov rcx,2
	div rcx

condition_check:
	cmp rax,50
	je _if_correct
	jmp _if_wrong
	
_if_correct:
	mov rsi,msg1
	mov rdx,18
	jmp _print
_if_wrong:
	mov rsi,msg2
	mov rdx,16
	jmp _print
_print:
	;printchar
	mov rax,1
	mov rdx,1
	syscall
_exit:
	mov rax,60
	xor rdi,rdi
	syscall

section .rodata
	db msg1 `devision correct\n`,0
	db msg2 `devision wrong\n`,0
