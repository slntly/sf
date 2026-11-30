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
    sub rsp, 1600
    mov rbp, rsp                ; use rbp as base (saves SIB byte in addressing)

    ; sys_uname(rbp)
    push SYS_UNAME
    pop rax
    mov rdi, rbp
    syscall

    ; sys_sysinfo(rbp + 400)
    push SYS_SYSINFO
    pop rax
    lea rdi, [rbp + 400]
    syscall

    ; --- LINE 1: OS ---
    xor ebx, ebx                ; line index 0
    call print_prefix

    mov edi, path_os
    call read_file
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
    jne .os_end
    inc rsi
.os_end:
    mov rdi, rsi
.os_find:
    mov al, [rdi]
    cmp al, '"'
    je .os_term
    cmp al, 10
    jbe .os_term
    inc rdi
    jmp .os_find
.os_term:
    mov byte [rdi], 0
    jmp .os_out
.os_fb:
    mov esi, os_str
.os_out:
    call print_str

    ; --- LINE 2: HOST ---
    call print_prefix

    mov edi, path_host
    call read_file
    test eax, eax
    jle .host_fb
    mov byte [rbp + rax + 511], 0
    lea rsi, [rbp + 512]
    jmp .host_out
.host_fb:
    mov esi, unk_str
.host_out:
    call print_str

    ; --- LINE 3: KERNEL ---
    call print_prefix
    lea rsi, [rbp + 130]        ; utsname.release
    call print_str

    ; --- LINE 4: UPTIME ---
    call print_prefix

    mov rax, [rbp + 400]        ; sysinfo.uptime
    cdq
    mov ecx, 3600
    div rcx
    push rdx
    call print_uint
    mov esi, h_str
    call print_str

    pop rax
    cdq
    mov ecx, 60
    div rcx
    call print_uint
    mov esi, m_str
    call print_str

    ; --- LINE 5: MEMORY ---
    call print_prefix

    mov r8d, [rbp + 504]        ; mem_unit
    test r8d, r8d
    jnz .mem_ok
    inc r8d
.mem_ok:
    mov rax, [rbp + 432]        ; totalram
    mul r8
    shr rax, 20
    mov r9, rax

    mov rax, [rbp + 440]        ; freeram
    add rax, [rbp + 456]        ; + bufferram
    mul r8
    shr rax, 20

    sub r9, rax                 ; r9 = used, keep total on stack
    add rax, r9                 ; restore total in rax
    push rax

    mov rax, r9
    call print_uint
    mov esi, slash_str
    call print_str
    pop rax
    call print_uint
    mov esi, mb_str
    call print_str

    ; --- LINE 6: SHELL ---
    call print_prefix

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
    mov rdi, rsi
.sh_slash:
    lodsb
    test al, al
    jz .sh_done
    cmp al, '/'
    jne .sh_slash
    mov rdi, rsi
    jmp .sh_slash
.sh_done:
    mov rsi, rdi
    jmp .sh_out
.env_next:
    add rcx, 8
    jmp .env_loop
.sh_fb:
    mov esi, unk_str
.sh_out:
    call print_str

    ; --- LINE 7: TUX FEET + GENERATED PALETTE ---
    mov esi, line7
    call print_str

    mov bl, '0'                 ; generate ANSI 40m..47m in a loop
.pal_loop:
    mov [pal_num], bl
    mov esi, pal_tpl
    call print_str
    inc bl
    cmp bl, '8'
    jb .pal_loop

    mov esi, pal_end
    call print_str

    ; sys_exit(0)
    push SYS_EXIT
    pop rax
    xor edi, edi
    syscall

; ==========================================================
; HELPERS
; ==========================================================

; Prints tux line[ebx] + cyan color + label[ebx] + reset, then increments ebx
print_prefix:
    movzx esi, byte [tux_tbl + rbx]
    add esi, l1
    call print_str
    mov esi, c_cyan
    call print_str
    movzx esi, byte [lbl_tbl + rbx]
    add esi, l1
    call print_str
    inc ebx
    mov esi, c_reset
    jmp print_str


read_file:
    push SYS_OPEN
    pop rax
    xor esi, esi
    syscall
    test eax, eax
    js .err

    mov edi, eax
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

print_str:
    mov rdi, rsi
    xor eax, eax
    or ecx, -1
    repne scasb
    not ecx
    dec ecx

    mov edx, ecx
    push 1
    pop rdi
    push SYS_WRITE
    pop rax
    syscall
    ret

print_uint:
    mov rcx, rsp
    sub rsp, 32
    dec rcx
    mov byte [rcx], 0
    mov edi, 10
.div:
    xor edx, edx
    div rdi
    add dl, '0'
    dec rcx
    mov [rcx], dl
    test rax, rax
    jnz .div

    mov rsi, rcx
    call print_str
    add rsp, 32
    ret

; ==========================================================
; DATA
; ==========================================================
tux_tbl   db 0, l2 - l1, l3 - l1, l4 - l1, l5 - l1, l6 - l1
lbl_tbl   db s_os - l1, s_host - l1, s_kern - l1, s_up - l1, s_mem - l1, s_sh - l1

l1        db "    .--.      ", 0
l2        db 10, "   |o_o |     ", 0
l3        db 10, "   |\_/ |     ", 0
l4        db 10, "  //   \ \    ", 0
l5        db 10, " (|     | )   ", 0
l6        db 10, "/'\_   _/`\   ", 0
line7     db 10, "\___)=(___/   ", 0

s_os      db "os      ", 0
s_host    db "host    ", 0
s_kern    db "kernel  ", 0
s_up      db "uptime  ", 0
s_mem     db "memory  ", 0
s_sh      db "shell   ", 0

c_cyan    db 27, "[1;36m", 0
c_reset   db 27, "[0m", 0
pal_tpl   db 27, "[4"
pal_num   db "0m   ", 0
pal_end   db 27, "[0m", 10, 0

path_os   db "/etc/os-release", 0
path_host db "/proc/sys/kernel/hostname", 0

unk_str   db "unknown", 0
os_str    db "Linux", 0
mb_str    db " MiB", 0
slash_str db " / ", 0
h_str     db "h ", 0
m_str     db "m", 0
