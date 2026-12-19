; SPDX-License-Identifier: GPL-3.0-or-later
; ---------------------------------------------------------------------------
; CHKMEM.ASM
; Check available conventional memory (in KB) for MS-DOS batch scripts.
; Target: MS-DOS .COM, Turbo Assembler (IDEAL mode), 8086/8088 only.
;
; Usage:
;   CHKMEM <required_kb> (1-640)
;
; Exit codes (ERRORLEVEL):
;   0   Available conventional memory >= required_kb
;   1   Available conventional memory <  required_kb
;   99  Missing or invalid argument
; ---------------------------------------------------------------------------

IDEAL
P8086

MODEL TINY
CODESEG
ORG 100h

Start:
    mov     si, 81h
    mov     cl, [BYTE ds:80h]
    xor     ch, ch
    or      cx, cx
    jz      @@BadArg

@@SkipLead:
    mov     al, [si]
    cmp     al, ' '
    je      @@NextLead
    cmp     al, 09h
    jne     @@ParseInit
@@NextLead:
    inc     si
    loop    @@SkipLead
    jmp     @@BadArg

@@ParseInit:
    xor     bx, bx              ; BX = requested KB

@@DigitLoop:
    mov     al, [si]
    cmp     al, 0Dh
    je      @@ParseDone
    cmp     al, ' '
    je      @@SkipTrail
    cmp     al, 09h
    je      @@SkipTrail
    cmp     al, '0'
    jb      @@BadArg
    cmp     al, '9'
    ja      @@BadArg

    sub     al, '0'
    cmp     bx, 64              ; > 64 * 10 always exceeds 640 KB
    ja      @@BadArg

    xor     ah, ah
    mov     dx, bx
    shl     dx, 1               ; *2
    mov     bx, dx
    shl     dx, 1               ; *4
    shl     dx, 1               ; *8
    add     bx, dx              ; *10
    add     bx, ax

    inc     si
    loop    @@DigitLoop
    jmp     @@ParseDone

@@SkipTrail:
    inc     si
    dec     cx
    jz      @@ParseDone
    mov     al, [si]
    cmp     al, 0Dh
    je      @@ParseDone
    cmp     al, ' '
    je      @@SkipTrail
    cmp     al, 09h
    je      @@SkipTrail
    jmp     @@BadArg

@@ParseDone:
    cmp     bx, 1
    jb      @@BadArg
    cmp     bx, 640
    ja      @@BadArg

    ; DOS allocates the largest free conventional memory block to a .COM
    ; program and records its top segment at PSP:[0002h].
    mov     ax, [WORD ds:0002h]
    mov     dx, cs
    sub     ax, dx              ; AX = available paragraphs
    mov     cl, 6
    shr     ax, cl              ; paragraphs / 64 = KB

    cmp     ax, bx
    jb      @@LowMem
    xor     al, al              ; ERRORLEVEL 0: enough memory
    jmp     @@Exit

@@LowMem:
    mov     al, 1               ; ERRORLEVEL 1: insufficient memory
    jmp     @@Exit

@@BadArg:
    mov     dx, OFFSET msg_usage
    mov     ah, 09h
    int     21h
    mov     al, 99              ; ERRORLEVEL 99: bad or missing argument

@@Exit:
    mov     ah, 4Ch
    int     21h

msg_usage DB "Usage: CHKMEM <required_kb>", 0Dh, 0Ah
          DB "Checks free conventional memory (1-640 KB).", 0Dh, 0Ah
          DB "returns ERRORLEVEL indicating memory status:", 0Dh, 0Ah
          DB " 0 = Available conventional memory >= required_kb", 0Dh, 0Ah
          DB " 1 = Available conventional memory <  required_kb", 0Dh, 0Ah
          DB "99 = Missing or invalid argument", 0Dh, 0Ah, '$'

END Start
