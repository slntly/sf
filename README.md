# sf

> sf — *simple* fetch

A tiny `pfetch`-like system information tool for Linux x86-64 written in 
pure assembly (FASM) with Tux ASCII art and zero external dependencies.

## Features

- **Pure Linux syscalls:** No `libc` or external libraries required (`uname`, `sysinfo`, `open`, `read`, `write`).
- **Tiny footprint:** ~1 KB static ELF64 binary.
- **Fast:** Single buffered `write` syscall for the entire output.
- **Displays:** OS, Host, Kernel, Uptime, Memory, Shell, and terminal color palette.

## Preview

![sf preview](image.png)

## Requirements

- Linux (x86-64)
- [FASM](https://flatassembler.net) (Flat Assembler)

## Build & Run

```bash
git clone https://github.com/slntly/sf.git
cd sf
fasm sf.asm && chmod +x sf && ./sf
```

## Installation

To make `sf` available system-wide:

```bash
sudo cp sf /usr/local/bin/
```

## License

[MIT](LICENSE)
