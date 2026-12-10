                  YOUR ASSEMBLY FILE
                  hello.s / hello.asm
                          |
                          |
                          v
                  ASSEMBLER (as / nasm)
                  ─────────────────────
                  - Converts instructions into machine-code bytes
                  - Creates sections (.text, .rodata, etc.)
                  - Records labels as section-relative offsets
                  - Generates relocation entries for unresolved references
                          |
                          v
                  hello.o  (ELF OBJECT FILE)
                  ─────────────────────────
                  Contains:

                  .text:
                    Machine-code instructions (e.g. 34 bytes)

                  .rodata:
                    Data bytes (e.g. 4 bytes: 68 69 0A 00)

                  Symbol table:
                    _start → offset 0 in .text
                    msg    → offset 0 in .rodata

                  Relocation entries:
                    "Fix up the reference to msg
                     in the instruction at .text + 10"
                          |
                          |
                          v
                  LINKER (ld)
                  ────────────
                  - Arranges input sections into the final executable
                  - Creates loadable segments (PT_LOAD)
                  - Assigns link-time virtual addresses
                  - Resolves relocations (fills in the displacement)
                  - Sets the ELF entry point to _start
                          |
                          v
                  hello  (FINAL ELF EXECUTABLE)
                  ─────────────────────────────
                  Contains:

                  ELF header
                  Program headers (PT_LOAD)
                  Executable segments
                  Resolved machine instructions
                  Entry point address
                          |
                          |
                          v
                  KERNEL (execve)
                  ───────────────
                  - Reads ELF program headers
                  - Establishes virtual memory mappings
                  - Applies load bias for PIE executables
                  - Maps segments with appropriate permissions
                  - Prepares the initial user stack
                  - Sets the initial instruction pointer to
                    the entry point (or dynamic linker entry)
                          |
                          |
                          v
                  CPU STARTS EXECUTING
                  ─────────────────────
                  RIP = entry point

                  Executes:

                  lea rsi, [rip + displacement]

                  RSI = next RIP + displacement

                  RSI now contains the runtime virtual
                  address of msg.
                          |
                          v
                  MEMORY ACCESS
                  ─────────────
                  CPU uses the virtual address
                          |
                          v
                  MMU / TLB / PAGE TABLES
                  ──────────────────────
                  Virtual address
                          |
                          v
                  Physical memory frame
                          |
                          v
                  Actual bytes: 68 69 0A 00
