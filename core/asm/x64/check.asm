; Windows x64 guarantees SSE2. No load crosses the end of the view.
.const
ALIGN 16
lowMask BYTE 16 DUP (31)
tabs BYTE 16 DUP (9)
lf BYTE 16 DUP (10)
cr BYTE 16 DUP (13)
.code
legal_asm PROC
    cmp rdx,16
    jb tail
vectors:
    movdqu xmm0,XMMWORD PTR [rcx]
    movdqa xmm1,xmm0
    pminub xmm1,XMMWORD PTR lowMask
    pcmpeqb xmm1,xmm0
    movdqa xmm2,xmm0
    pcmpeqb xmm2,XMMWORD PTR tabs
    movdqa xmm3,xmm0
    pcmpeqb xmm3,XMMWORD PTR lf
    pcmpeqb xmm0,XMMWORD PTR cr
    por xmm2,xmm3
    por xmm2,xmm0
    pandn xmm2,xmm1
    pmovmskb eax,xmm2
    test eax,eax
    jnz invalid
    add rcx,16
    sub rdx,16
    cmp rdx,16
    jae vectors
tail:
    test rdx,rdx
    jz good
    movzx eax,BYTE PTR [rcx]
    cmp eax,32
    jae advance
    cmp eax,9
    je advance
    cmp eax,10
    je advance
    cmp eax,13
    jne invalid
advance:
    inc rcx
    dec rdx
    jmp tail
good:
    mov eax,1
    ret
invalid:
    xor eax,eax
    ret
legal_asm ENDP
END
