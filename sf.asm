format ELF64 executable 3
entry start

SYS_READ    = 0
SYS_WRITE   = 1
SYS_OPEN    = 2
SYS_CLOSE   = 3
SYS_UNAME   = 63
SYS_SYSINFO = 99
SYS_EXIT    = 60

segment readable writeable executable

start:
    mov r12, rsp                ; save initial stack pointer for envp
    sub rsp, 3200
    mov rbp, rsp                ; rbp+0: utsname, rbp+400: sysinfo, rbp+512: file_buf, rbp+1600: out_buf

    ; sys_uname(rbp)
    push SYS_UNAME
    pop rax
    push rbp
    pop rdi
    syscall

    ; sys_sysinfo(rbp + 400)
    push SYS_SYSINFO
    pop rax
    lea rdi, [rbp + 400]
    syscall

    lea rdi, [rbp + 1600]       ; RDI = output buffer cursor
    mov r13d, tux_art           ; R13 = pointer to current tux line
    mov r14d, labels            ; R14 = pointer to current label

    ; --- LINE 1: OS ---
    call add_prefix
    push rdi
    mov edi, path_os
    call read_file
    pop rdi
    test eax, eax
    jle .os_fb

    mov byte [rbp + rax + 512], 0
    lea rsi, [rbp + 512]
.os_scan:
    lodsb
    test al, al
    jz .os_fb
    cmp dword [rsi-1], 'PRET'
    jne .os_scan
    cmp dword [rsi+3], 'TY_N'
    jne .os_scan
    cmp dword [rsi+7], 'AME='
    jne .os_scan

    add rsi, 11
    cmp byte [rsi], '"'
    jne .os_copy
    inc rsi
.os_copy:
    lodsb
    cmp al, '"'
    je .line2
    cmp al, 10
    jbe .line2
    stosb
    jmp .os_copy
.os_fb:
    mov esi, os_str
    call add_str

    ; --- LINE 2: HOST ---
.line2:
    call add_prefix
    push rdi
    mov edi, path_host
    call read_file
    pop rdi
    test eax, eax
    jle .host_fb
    mov byte [rbp + rax + 511], 0
    lea rsi, [rbp + 512]
    jmp .host_out
.host_fb:
    mov esi, os_str
.host_out:
    call add_str

    ; --- LINE 3: KERNEL ---
    call add_prefix
    lea rsi, [rbp + 130]        ; utsname.release
    call add_str

    ; --- LINE 4: UPTIME ---
    call add_prefix
    mov rax, [rbp + 400]        ; uptime in seconds
    cdq
    mov ecx, 3600
    div rcx
    push rdx
    call add_uint
    mov esi, h_str
    call add_str

    pop rax
    cdq
    mov ecx, 60
    div rcx
    call add_uint
    mov al, 'm'
    stosb

    ; --- LINE 5: MEMORY (/proc/meminfo) ---
    call add_prefix
    push rdi
    mov edi, path_mem
    call read_file
    pop rdi
    test eax, eax
    jle .mem_done

    mov byte [rbp + rax + 512], 0
    lea rsi, [rbp + 512]

    ; Line 1 of /proc/meminfo: MemTotal
    call parse_uint
    mov r9, rax                 ; r9 = MemTotal in kB

    ; Skip to line 2 (MemFree), then to line 3 (MemAvailable)
    call next_line
    call next_line
    call parse_uint             ; rax = MemAvailable in kB

    neg rax
    add rax, r9                 ; rax = MemTotal - MemAvailable (Used kB)
    shr rax, 10                 ; convert kB to MiB
    call add_uint

    mov esi, slash_str
    call add_str

    shr r9, 10                  ; convert Total kB to MiB
    xchg rax, r9
    call add_uint

    mov esi, mb_str
    call add_str
.mem_done:

    ; --- LINE 6: SHELL ---
    call add_prefix
    mov rcx, [r12]              ; argc
    lea rcx, [r12 + rcx*8 + 16] ; envp
.env_loop:
    mov rsi, [rcx]
    test rsi, rsi
    jz .sh_fb
    cmp dword [rsi], 'SHEL'
    jne .env_next
    cmp word [rsi+4], 'L='
    jne .env_next

    add rsi, 6
    mov rdx, rsi
.sh_slash:
    lodsb
    test al, al
    jz .sh_done
    cmp al, '/'
    jne .sh_slash
    mov rdx, rsi
    jmp .sh_slash
.sh_done:
    mov rsi, rdx
    jmp .sh_out
.env_next:
    add rcx, 8
    jmp .env_loop
.sh_fb:
    mov esi, os_str
.sh_out:
    call add_str

    ; --- LINE 7: TUX FEET + PALETTE ---
    mov rsi, r13
    call add_str

.pal_loop:
    mov esi, pal_tpl
    call add_str
    inc byte [pal_num]
    cmp byte [pal_num], '8'
    jb .pal_loop

    mov esi, c_reset
    call add_str
    mov al, 10
    stosb

    ; Single sys_write for entire buffer
    lea rsi, [rbp + 1600]
    mov rdx, rdi
    sub rdx, rsi
    push SYS_WRITE
    pop rax
    mov edi, eax
    syscall

    ; sys_exit(0)
    push SYS_EXIT
    pop rax
    xor edi, edi
    syscall

; ==========================================================
; HELPERS
; ==========================================================

; Advances RSI past the next newline character
next_line:
    lodsb
    test al, al
    jz .done
    cmp al, 10
    jne next_line
.done:
    ret

; Skips non-digits in RSI and parses an unsigned integer into RAX
parse_uint:
    xor eax, eax
    xor ecx, ecx
.skip:
    mov cl, [rsi]
    test cl, cl
    jz .done
    inc rsi
    sub cl, '0'
    cmp cl, 9
    ja .skip
.digit:
    imul rax, 10
    add rax, rcx
    mov cl, [rsi]
    sub cl, '0'
    cmp cl, 9
    ja .done
    inc rsi
    jmp .digit
.done:
    ret

add_prefix:
    cmp r13d, tux_art
    je .no_nl
    mov al, 10
    stosb
.no_nl:
    mov rdx, rdi
    mov rsi, r13
    call add_str
    mov r13, rsi

    mov ecx, 14
    call pad_spaces

    mov esi, c_cyan
    call add_str

    mov rdx, rdi
    mov rsi, r14
    call add_str
    mov r14, rsi

    mov ecx, 8
    call pad_spaces

    mov esi, c_reset
    jmp add_str

pad_spaces:
    sub rcx, rdi
    add rcx, rdx
    mov al, ' '
    rep stosb
    ret

add_str:
    lodsb
    test al, al
    jz .done
    stosb
    jmp add_str
.done:
    ret

add_uint:
    xor edx, edx
    mov ecx, 10
    div rcx
    push rdx
    test rax, rax
    jz .print
    call add_uint
.print:
    pop rax
    add al, '0'
    stosb
    ret

read_file:
    push SYS_OPEN
    pop rax
    xor esi, esi
    syscall
    test eax, eax
    js .err

    xchg edi, eax
    xor eax, eax
    lea rsi, [rbp + 512]
    mov edx, 1023
    syscall
    push rax

    push SYS_CLOSE
    pop rax
    syscall
    pop rax
.err:
    ret

; ==========================================================
; DATA
; ==========================================================
tux_art   db "    .--.", 0
          db "   |o_o |", 0
          db "   |\_/ |", 0
          db "  //   \ \", 0
          db " (|     | )", 0
          db "/'\_   _/`\", 0
          db 10, "\___)=(___/   ", 0

labels    db "os", 0, "host", 0, "kernel", 0, "uptime", 0, "memory", 0, "shell", 0

c_cyan    db 27, "[1;36m", 0
c_reset   db 27, "[0m", 0
pal_tpl   db 27, "[4"
pal_num   db "0m   ", 0

path_os   db "/etc/os-release", 0
path_host db "/proc/sys/kernel/hostname", 0
path_mem  db "/proc/meminfo", 0

os_str    db "Linux", 0
mb_str    db " MiB", 0
slash_str db " / ", 0
h_str     db "h ", 0
