Labels & jumps:




my_label:              # a label (just a name for an address)
    jmp  my_label      # infinite loop
    jne  .done         # conditional jump
.done:
    ret   
 A label is just a symbol the assembler replaces with the address of the next instruction. jmp label = set RIP to that address. call label = push RIP+1 onto stack, then jump. ret = pop stack into RIP.
