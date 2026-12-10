## **2.14 Labels and Jumps: How Does Assembly Change Execution Flow?**

So far, we've mostly written instructions one after another. The CPU executes one instruction, moves to the next, executes that one, and continues.

But what if we don't want that?

What if we want to jump to another location, repeat some instructions, or call a function?

That's where **labels and jumps** come in.

### **1. Labels: Giving Names to Locations**

A label is simply a name attached to a location in your assembly code.

```
my_label:
    mov rax, 1
    syscall
```

Here, `my_label` identifies the location of the first instruction.

The assembler records the label as a symbol and associates it with the corresponding offset in the section. The linker resolves references to that symbol when necessary.

You can give a label almost any valid name:

```
start:
loop_here:
my_function:
banana:
```

The name itself doesn't mean anything to the CPU. It's just a convenient way for us to refer to locations.

### **2. JMP: Unconditional Jump**

Now let's say we want execution to jump back to `my_label`.

```
my_label:
    jmp my_label
```

What happens?

The `jmp` instruction changes the instruction pointer (`RIP`) to the target location.

The CPU then continues executing from there.

Since we're jumping back to the same instruction forever, we've created an infinite loop.

```
       my_label:
            |
            v
        jmp my_label
            |
            |
            +----------+
            |          |
            +----------+
               (repeat)
```

Simple!

### **3. Conditional Jumps**

But sometimes we don't want to jump unconditionally.

We want to jump only when some condition is satisfied.

That's where conditional jumps come in.

For example:

```
    cmp rax, 10
    jne .done

    ; More instructions here

.done:
    ret
```

What's happening?

First:

```
cmp rax, 10
```

The `cmp` instruction compares the two operands by internally performing a subtraction and updating the processor's status flags. It doesn't store the subtraction result.

Then:

```
jne .done
```

`jne` means **Jump if Not Equal**.

It checks the Zero Flag (`ZF`):

- `ZF = 0`: The values were not equal, so jump.
- `ZF = 1`: The values were equal, so continue to the next instruction.

There are plenty of other conditional jumps:

| Instruction   | Meaning                           | Condition              |
| ------------- | --------------------------------- | ---------------------- |
| `je` / `jz`   | Jump if equal / zero              | `ZF = 1`               |
| `jne` / `jnz` | Jump if not equal / not zero      | `ZF = 0`               |
| `jg`          | Jump if greater (signed)          | `ZF = 0` and `SF = OF` |
| `jl`          | Jump if less (signed)             | `SF ≠ OF`              |
| `ja`          | Jump if above (unsigned)          | `CF = 0` and `ZF = 0`  |
| `jb`          | Jump if below (unsigned)          | `CF = 1`               |
| `jge`         | Jump if greater or equal (signed) | `SF = OF`              |
| `jle`         | Jump if less or equal (signed)    | `ZF = 1` or `SF ≠ OF`  |

Notice that signed and unsigned comparisons have different jump instructions. That's because the processor interprets the same bits differently depending on whether we're treating them as signed or unsigned numbers.

### **4. CALL: Jumping to a Function**

Now, what if we want to execute some code somewhere else and then come back?

That's what `call` is for.

```
section .text
global _start

_start:
    call my_function

    mov rax, 60
    xor rdi, rdi
    syscall

my_function:
    mov rax, 1
    ret
```

When the CPU executes:

```
call my_function
```

Two things happen:

1. The CPU pushes the address of the instruction immediately following `call` onto the stack.
2. It transfers execution to `my_function`.

Why push that address?

Because the processor needs to remember where execution should continue after the function finishes.

### **5. RET: Returning to the Caller**

Inside our function, we have:

```
ret
```

The `ret` instruction does the opposite of the return-address part of `call`.

It pops the return address from the stack into `RIP`.

Execution continues from that address.

So the relationship is:

```
             CALL
               |
               v
      Push return address
               |
               v
       Jump to function
               |
               v
        Execute function
               |
               v
             RET
               |
               v
       Pop return address
               |
               v
       Continue execution
```

Notice that `call` and `ret` work together using the stack.

`ret` doesn't know the function's name. It simply takes the address currently stored at the top of the stack and transfers execution there.

That's why a corrupted stack or an incorrect return address can cause a program to crash.

### **Quick Reference**

| Instruction  | What it does                       |
| ------------ | ---------------------------------- |
| `jmp label`  | Jump unconditionally to a location |
| `je label`   | Jump if equal                      |
| `jne label`  | Jump if not equal                  |
| `jg label`   | Jump if greater (signed)           |
| `jl label`   | Jump if less (signed)              |
| `ja label`   | Jump if above (unsigned)           |
| `jb label`   | Jump if below (unsigned)           |
| `call label` | Push return address and jump       |
| `ret`        | Pop return address and jump back   |

**One little NASM detail:** Labels beginning with a dot, such as `.done`, are local labels. They're associated with the preceding non-local label, such as `_start` or `my_function`.

And remember:

- `jmp` changes `RIP`.
- Conditional jumps change `RIP` only when their condition is satisfied.
- `call` saves the return address on the stack before jumping.
- `ret` retrieves that return address and resumes execution.

That's how assembly implements loops, branches, and function calls.
