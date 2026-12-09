low
┌─────────────────────┐
│     .rodata         │  ← strings, constants
├─────────────────────┤
│     .data           │  ← int x = 5;
├─────────────────────┤
│     .bss            │  ← int y;  (zero filled, no bytes in file)
├─────────────────────┤
│     .text           │  ← your instructions
├─────────────────────┤
│     (heap)          │  ← grows UP (brk/mmap)
├─────────────────────┤
│                     │
│                     │  ← gap
│                     │
├─────────────────────┤
│     stack           │  ← grows DOWN
│   [rsp]             │  ← top of stack (lowest address)
│   ...               │
│   [rbp]             │  ← frame pointer
└─────────────────────┘
high   
