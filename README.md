# sf

> sf — *simple* fetch

A tiny `pfetch`-like system information tool for Linux x86-64 written in 
pure assembly (FASM) with Tux ASCII art and zero external dependencies.

## Features

- **Exact 1000-byte binary:** Static ELF64 executable built directly with FASM (under 1 KiB).
- **Zero dependencies:** Communicates directly with the Linux kernel via raw syscalls (`uname`, `sysinfo`, `open`, `read`, `write`).
- **Single-write output:** Formats the entire output on the stack and flushes it in one `write` call.
- **System info:** Shows OS, host, kernel, uptime, memory, shell, and terminal color blocks.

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
