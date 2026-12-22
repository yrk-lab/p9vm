/*
 * cr8.S: multiboot guest: go to 64-bit mode, write CR8, read it back,
 * and leave it at 15, where 64-bit Windows also puts it.
 * Right: a triple fault, on which vmx exits.  A wrong value read: hlt
 * for ever.  CR8 not trapped: the host's interrupts stay blocked.
 */
	.code32
	.text
	.globl _start
_start:
	jmp go
	.align 4
mb:	.long 0x1BADB002, 0x00010000, -(0x1BADB002+0x00010000)
	.long mb, _start, _end, _end, _start
go:	cli
	/* identity map the first 2 MB: tables at 0x200000 */
	movl $0x200000, %edi
	xorl %eax, %eax
	movl $(3*1024), %ecx
	cld
	rep stosl
	movl $0x201003, 0x200000
	movl $0x202003, 0x201000
	movl $0x000083, 0x202000
	movl $0x200000, %eax
	movl %eax, %cr3
	movl %cr4, %eax
	orl $0x20, %eax
	movl %eax, %cr4
	movl $0xC0000080, %ecx
	rdmsr
	orl $0x100, %eax
	wrmsr
	movl %cr0, %eax
	orl $0x80000001, %eax
	movl %eax, %cr0
	lgdt gdtr
	ljmp $8, $long
	.code64
long:
	movq $5, %rax
	movq %rax, %cr8
	xorl %eax, %eax
	movq %cr8, %rax
	cmpq $5, %rax
	jne bad
	movq $15, %rax
	movq %rax, %cr8
	movl $50000000, %ecx
1:	decl %ecx
	jnz 1b
	movq %cr8, %rbx
	cmpq $15, %rbx
	jne bad
	lidt nul
	ud2
bad:	hlt
	jmp bad
	.align 8
gdt:	.quad 0, 0x00209A0000000000, 0x0000920000000000
gdtr:	.word 23
	.long gdt
	.align 8
nul:	.word 0
	.quad 0
