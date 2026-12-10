your .s file
    │
    ▼
  as (assembler)
    │  - translates instructions → bytes
    │  - records labels as offsets within each section
    │  - emits relocation entries for cross-section references (msg)
    │
    ▼
  hello.o  (object file, ELF)
    │  contains:
    │    .text section: 34 bytes of machine code
    │    .rodata section: 4 bytes (h, i, \n, \0)
    │    symbol table: _start → offset 0 in .text, msg → offset 0 in .rodata
    │    relocations: "fix up the lea at offset 10 in .text to point to msg"
    │
    ▼
  ld (linker)
    │  - picks base addresses for each section
    │  - resolves relocations (fills in the 0x???? offsets)
    │  - sets entry point to _start's final address
    │
    ▼
  hello  (final ELF executable)
    │
    ▼
  kernel (at execve)
    │  - reads ELF program headers
    │  - maps .text at some base (e.g. 0x55a3f2400000)
    │  - maps .rodata at base + 0x1000
    │  - sets RIP = entry point = base + 0
    │  - sets RSP = top of stack
    │
    ▼
  CPU starts executing at _start   
