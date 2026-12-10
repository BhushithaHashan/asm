## **1. Anatomy of an Assembly (**`.s`**) File**

An assembly source file is typically organized into sections. Each section holds a particular kind of content.

```
.section .rodata       # Read-only data: strings and constants

.section .data         # Initialized global and static variables

.section .bss          # Uninitialized, zero-initialized variables

.section .text         # Executable instructions
```

| Section   | Purpose                                   | Typical memory permissions |
| --------- | ----------------------------------------- | -------------------------- |
| `.rodata` | Strings and read-only constants           | Read                       |
| `.data`   | Initialized global and static variables   | Read + Write               |
| `.bss`    | Uninitialized global and static variables | Read + Write               |
| `.text`   | Actual machine instructions               | Read + Execute             |

**Remember:** These are conventional section names, not CPU instructions. The assembler organizes the contents into sections, the linker arranges them into ELF segments, and the kernel maps those segments into the process's virtual address space with the appropriate permissions.
