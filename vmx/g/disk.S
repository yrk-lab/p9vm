/*
 * disk.S: a boot sector that prints a dot and reads 64 sectors from
 * its disk, for ever: a guest with a BIOS, a screen and a disk, for
 * the tests where there is no other disk0.
 */
	.code16
	.text
	.globl _start
_start:	cli
	xorw %ax, %ax
	movw %ax, %ds
	movw %ax, %ss
	movw $0x7c00, %sp
	sti
	movb %dl, drive
1:	movw $0x0e2e, %ax
	movw $7, %bx
	int $0x10
	movb $0x42, %ah
	movb drive, %dl
	movw $packet, %si
	int $0x13
	jnc 1b
	movw $0x0e21, %ax
	int $0x10
	hlt
	jmp 1b
	.align 4
packet:	.byte 16, 0
	.word 64, 0, 0x1000
	.long 0, 0
drive:	.byte 0
	.org 510
	.word 0xaa55
