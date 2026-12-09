1. Anatomy of a .s file
.section .rodata       # readonly data (string literals, constants)
.section .data         # initialized globals
.section .bss          # uninitialized globals (zeroed by OS at load)
.section .text         # actual instructions (read-only, executable)   
