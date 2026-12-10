# From a Label to a Virtual Address: How Does It Actually Work?

All right, we've written our assembly program. We have sections, labels, instructions, and some data. The assembler turns it into an object file, the linker turns that into an executable, and eventually the kernel loads it into memory.

But there's something we haven't properly answered yet.

When we write:

```asm
lea rsi, [rel msg]
```

How does `msg` actually become a real address in our process's virtual address space?

I mean, when we write:

```asm
msg:
    db "hi", 10
```

We're not specifying some address like `0x555555556000`, are we?

We're just giving the data a name.

So how does the CPU eventually know where that string lives?

Let's follow that little `msg` label through the entire journey. We'll start with the assembly file, follow it through the assembler and linker, and finally see what happens when the CPU executes the instruction.

## First, Let's Look at Our Program

Here's the program we'll use throughout this article:

```asm
section .text
global _start

_start:
    mov rax, 1
    mov rdi, 1
    lea rsi, [rel msg]
    mov rdx, 3
    syscall

    mov rax, 60
    xor rdi, rdi
    syscall

section .rodata

msg:
    db "hi", 10
```

We're using NASM syntax and writing a Linux x86-64 program.

The program makes a `write` syscall to print `hi`, followed by a newline, and then exits.

Nothing fancy.

But notice this instruction:

```asm
lea rsi, [rel msg]
```

We're putting the address of `msg` into `rsi`.

The question is: how does the assembler know that address?

Well, it doesn't know the final runtime address. And that's perfectly fine.

To understand why, we need to go back to the assembler.

## Step 1: The Assembler Just Counts Bytes

Let's start with:

```asm
section .text

_start:
    mov rax, 1
    mov rdi, 1
    lea rsi, [rel msg]
    mov rdx, 3
    syscall
```

When the assembler processes this section, it maintains a location counter.

Think of it as a number that tells the assembler how far it has progressed through the current section.

Initially:

```text
.text location counter = 0
```

The assembler processes the first instruction, determines its machine-code encoding, and advances the counter by the number of bytes it generated.

Then it processes the next instruction and does the same thing.

Eventually, it reaches:

```asm
_start:
```

The assembler records the current offset against the symbol `_start`.

In our example, `_start` is at offset `0` in `.text`.

Now, what happens when it encounters:

```asm
section .rodata

msg:
    db "hi", 10
```

It switches to another section.

The `.rodata` section has its own location counter.

So `msg` can also be at offset `0`, but this time it means offset `0` in `.rodata`.

We now have something like:

```text
.text
--------------------------------
_start = offset 0

    machine-code instructions
    machine-code instructions
    machine-code instructions
    ...


.rodata
--------------------------------
msg = offset 0

    68 69 0A
```

See what's happening?

The assembler isn't assigning final virtual addresses here.

It's simply keeping track of where everything belongs inside its respective section.

And that's enough for now.

### But What About `lea rsi, [rel msg]`?

Here's where it gets interesting.

The assembler reaches:

```asm
lea rsi, [rel msg]
```

It knows how to generate the machine instruction for `lea`.

But it needs to fill in a displacement that tells the CPU how far away `msg` is from the instruction pointer.

The problem?

`msg` belongs to another section, and the final placement of `.rodata` hasn't been decided yet.

The assembler doesn't know the final distance.

So what does it do?

It generates the instruction with an unresolved displacement and records something called a **relocation entry**.

Think of the relocation entry as a small note attached to the object file:

"Hey linker, this instruction needs to reference `msg`. Once you've arranged the sections, come back and calculate the correct displacement."

That's essentially what relocation is about: identifying references that need to be fixed up when more information becomes available.

## Step 2: What Does the Object File Actually Contain?

We can assemble our program:

```bash
nasm -f elf64 hello.asm -o hello.o
```

Now we have:

```text
hello.o
```

This is an ELF relocatable object file.

It contains several important things.

**First, the sections.**

```text
.text
    Machine-code instructions

.rodata
    68 69 0A
```

**Second, the symbol table.**

It records information about symbols such as:

```text
_start → .text + offset
msg    → .rodata + offset
```

**Third, relocation information.**

It tells the linker that the instruction referencing `msg` needs its displacement resolved.

So our object file doesn't simply contain a bunch of bytes.

It also contains information about how those bytes relate to one another.

You can inspect all of this yourself:

```bash
readelf -SW hello.o
```

This displays the sections.

```bash
readelf -sW hello.o
```

This displays the symbol table.

And:

```bash
readelf -rW hello.o
```

This displays the relocation entries.

You can even combine disassembly and relocation information:

```bash
objdump -dr -Mintel hello.o
```

Look for the `lea` instruction and its relocation entry.

Pretty cool, isn't it?

## Step 3: The Linker Finally Knows Where Everything Goes

Now let's give our object file to the linker.

```bash
ld -o hello -e _start hello.o
```

The linker takes the object file and starts arranging its contents into a final executable.

Remember our two sections?

```text
.text
.rodata
```

The linker decides how these sections are laid out in the final ELF executable.

It also creates program headers describing how the executable should be loaded into memory.

In particular, we're interested in something called `PT_LOAD`.

A `PT_LOAD` entry describes a loadable segment.

It contains information such as:

| Field | Meaning |
|---|---|
| `p_offset` | Where the segment begins in the executable file |
| `p_vaddr` | Its intended virtual address |
| `p_filesz` | Number of bytes supplied by the file |
| `p_memsz` | Number of bytes required in memory |
| `p_flags` | Memory permissions |
| `p_align` | Alignment requirements |

Notice something important.

We're no longer talking only about section-relative offsets.

The linker has now created a layout with link-time virtual addresses.

Let's use a simplified example.

Imagine the linker creates the following layout:

```text
ELF virtual addresses

0x1000  ┌──────────────────────┐
        │                      │
        │       .text          │
        │                      │
0x2000  ├──────────────────────┤
        │                      │
        │       .rodata        │
        │                      │
        │       msg            │
        └──────────────────────┘
```

For our example, we'll assume:

```text
_start = 0x1000
msg    = 0x2000
```

These are illustrative link-time virtual addresses, not actual addresses chosen at runtime.

Now the linker has enough information to resolve the relocation.

Remember the instruction?

```asm
lea rsi, [rel msg]
```

The CPU uses RIP-relative addressing here.

That means the address is calculated using:

```text
Target = next RIP + displacement
```

Suppose the instruction ends at:

```text
Next RIP = 0x1018
```

And our string is at:

```text
msg = 0x2000
```

The linker can calculate:

```text
displacement = 0x2000 - 0x1018

displacement = 0xFE8
```

So the final instruction contains a displacement of `0xFE8`.

The important thing is that the linker doesn't need to put the absolute address `0x2000` into this instruction.

It only needs to encode the distance between the instruction and the string.

And that's the whole reason RIP-relative addressing is so useful.

The linker has resolved the reference, and the final executable now knows how the instruction relates to `msg`.

## Wait, What Happens When ASLR Gets Involved?

All right, we've got our final executable.

But we haven't run it yet.

Remember ASLR? Address Space Layout Randomization?

On a modern Linux system, an executable built as PIE can be loaded at different virtual addresses between executions.

So, even though the linker established a layout like:

```text
.text   = 0x1000
.rodata = 0x2000
```

The kernel doesn't necessarily have to place the PIE executable at those exact addresses.

Instead, it chooses a runtime load bias.

Let's say the kernel chooses:

```text
Load bias = 0x555555554000
```

Now we can calculate the actual runtime addresses.

The formula is:

\[
\text{Runtime VA} = \text{Load bias} + \text{ELF VA}
\]

Therefore:

```text
.text:

0x555555554000 + 0x1000
= 0x555555555000


.rodata:

0x555555554000 + 0x2000
= 0x555555556000
```

Our layout now looks like this:

```text
Process virtual address space

0x555555555000  ┌──────────────────────┐
                │                      │
                │       .text          │
                │                      │
0x555555556000  ├──────────────────────┤
                │                      │
                │       .rodata        │
                │                      │
                │       msg            │
                └──────────────────────┘
```

The program has moved, but its internal layout hasn't changed.

The distance between `.text` and `.rodata` is still the same.

And that's important because our instruction already contains the displacement:

```text
0xFE8
```

The linker doesn't have to rewrite that displacement just because the entire executable moves by the same load bias.

We'll see why when the CPU executes it.

One clarification: the linker also doesn't necessarily create one separate loadable segment for every section. It groups sections into one or more `PT_LOAD` segments, and those segments carry the memory permissions.

## Step 4: What Does the Kernel Actually Do?

Now let's execute our program:

```bash
./hello
```

This eventually leads to the `execve()` system call.

The Linux ELF loader takes over.

It reads the executable's ELF headers and program headers and identifies the `PT_LOAD` segments.

For each loadable segment, it establishes the corresponding virtual memory mappings.

Conceptually, it does something like this:

```text
1. Read the ELF program headers.

2. Determine the load bias.

3. Establish mappings for PT_LOAD segments.

4. Apply the segment permissions.

5. Prepare the initial stack.

6. Set up the initial execution state.

7. Begin execution at the entry point.
```

For our PIE example, the kernel uses the load bias when calculating the runtime location of each segment.

For a traditional non-PIE `ET_EXEC` executable, the linker-provided virtual addresses are normally used without a randomized load bias.

Now, here's another detail worth understanding.

When we say the kernel maps a segment, we don't mean it necessarily copies the entire executable into physical RAM immediately.

The kernel establishes virtual memory mappings backed by the executable file.

Physical pages can be brought into memory when they're first accessed. This is part of demand paging.

The kernel also uses the segment's permissions to establish appropriate memory protections.

For example:

```text
.text      → Read + Execute
.rodata    → Read
.data      → Read + Write
```

The exact grouping depends on the linker's output.

And what about the page tables?

Well, those are what ultimately allow the processor to translate virtual addresses into physical addresses.

Think about the distinction:

```text
Virtual address
      |
      v
 Page tables
      |
      v
Physical memory
```

The address we're calculating in our assembly program is a **virtual address**, not a physical address.

The kernel manages the mappings, and the processor's MMU handles address translation when memory is accessed.

We don't need to know which physical RAM frame contains our string.

We only need its virtual address.

## Step 5: The CPU Finally Executes `lea`

All right, we've reached the interesting part.

Our program is loaded, the segments are mapped, and the CPU starts executing at `_start`.

Eventually, it reaches:

```asm
lea rsi, [rel msg]
```

Let's assume the runtime layout we calculated earlier:

```text
.text   starts at 0x555555555000
.rodata starts at 0x555555556000
```

And remember that the linker resolved the displacement to:

```text
0xFE8
```

Suppose the instruction begins at:

```text
RIP = 0x555555555013
```

For simplicity, let's assume the instruction is seven bytes long.

Once the CPU has fetched and decoded the instruction, the next instruction pointer is:

```text
Next RIP = 0x55555555501A
```

Now the CPU executes the `lea`.

It calculates:

```text
RSI = Next RIP + displacement
```

Substitute our values:

```text
RSI = 0x55555555501A + 0xFE6
```

Which gives:

```text
RSI = 0x555555556000
```

And that's our string!

The register `rsi` now contains the virtual address of `msg`.

Notice what happened.

The CPU didn't need to know anything about ELF sections, symbol tables, relocation entries, or linkers.

It simply executed the instruction using the current RIP and the displacement encoded in the machine code.

And here's an especially important detail:

**`lea` does not read the memory at the calculated address.**

It performs address arithmetic and places the result in the destination register.

The page tables don't need to translate the target address just because `lea` calculated it.

Translation is needed when that address is actually used to access memory.

For example, our next instruction is:

```asm
syscall
```

We're making the `write` syscall, and `rsi` contains the address of the buffer.

The kernel then needs to access the user's memory at that virtual address to obtain the three bytes we want to print.

That's when the memory-access machinery becomes involved.

So, keep these two operations separate:

```text
lea rsi, [rel msg]

Calculate the virtual address.
Put it in RSI.
```

Versus:

```text
Access memory at RSI.

Translate the virtual address.
Read the actual bytes.
```

Two different things!

## One Important NASM Detail: `mov` vs `lea`

Before we finish, there's something I want to point out.

You might have seen assembly examples using:

```asm
mov rsi, msg
```

And others using:

```asm
lea rsi, [rel msg]
```

Are they the same?

Not quite.

In NASM, this:

```asm
mov rsi, msg
```

loads the address represented by the symbol as an immediate value. It requires an absolute address relocation and is generally unsuitable for a PIE executable without additional handling.

This:

```asm
lea rsi, [rel msg]
```

calculates the address using RIP-relative addressing.

And this:

```asm
mov rsi, [rel msg]
```

is different again. It reads the contents stored at the memory location `msg` and puts those contents into `rsi`.

Three different things!

For our program, we want the address of the string, not the contents of the string.

That's why we use:

```asm
lea rsi, [rel msg]
```

NASM also provides:

```asm
default rel
```

This makes RIP-relative addressing the default for applicable registerless memory operands in 64-bit mode. But being explicit with `[rel msg]` is useful while learning because you can see exactly what's happening.

## Let's Inspect the Whole Thing Ourselves

Enough talking. Let's actually build the program.

Save the assembly source as:

```text
hello.asm
```

Assemble it:

```bash
nasm -f elf64 hello.asm -o hello.o
```

Inspect the sections:

```bash
readelf -SW hello.o
```

Inspect the symbols:

```bash
readelf -sW hello.o
```

Inspect relocations:

```bash
readelf -rW hello.o
```

Disassemble the object file:

```bash
objdump -dr -Mintel hello.o
```

Now link it:

```bash
ld -o hello -e _start hello.o
```

Inspect the final program headers:

```bash
readelf -lW hello
```

And inspect the final entry point:

```bash
readelf -h hello
```

You can also inspect the program's memory mappings while it's running, for example by temporarily adding a pause to your program:

```bash
cat /proc/<pid>/maps
```

Compare the virtual addresses in the memory map with the addresses described by the ELF program headers.

You'll start seeing how the executable's link-time layout becomes part of an actual process address space.

## The Whole Journey in One Picture

Let's put everything together.

```text
YOUR ASSEMBLY FILE
──────────────────────────────────

section .text
_start:
    lea rsi, [rel msg]

section .rodata
msg:
    db "hi", 10

              |
              v

ASSEMBLER (NASM)
──────────────────────────────────

    Creates .text and .rodata

    Records:
        _start → offset in .text
        msg    → offset in .rodata

    Generates a relocation entry
    for the reference to msg.

              |
              v

hello.o
──────────────────────────────────

    Sections
    Symbol table
    Relocation entries

              |
              v

LINKER (ld)
──────────────────────────────────

    Arranges sections into segments.

    Assigns link-time virtual addresses.

    Resolves the relocation.

    Creates ELF program headers.

              |
              v

hello (ELF EXECUTABLE)
──────────────────────────────────

    PT_LOAD segments
    ELF entry point
    Resolved machine instructions

              |
              v

KERNEL (execve)
──────────────────────────────────

    Reads ELF program headers.

    Establishes virtual memory mappings.

    Applies the load bias if required.

    Prepares the stack and registers.

              |
              v

CPU
──────────────────────────────────

    Executes:

    lea rsi, [rip + displacement]

    Calculates:

    RSI = next RIP + displacement

    RSI now contains the virtual
    address of msg.
```

## One Last Thing

I want you to remember one particular distinction from this article.

When the assembler records:

```text
msg = offset 0 in .rodata
```

That's not a virtual address.

When the linker arranges the executable and gives `msg` a link-time virtual address, that's still not necessarily the address where it will appear when your program runs.

And when the kernel loads a PIE executable, it can apply a load bias to that layout.

The CPU doesn't have to understand any of this.

It simply executes the machine instructions using the runtime addresses and relative displacements that are already available.

So, the journey looks like this:

**Assembler:** "I know where `msg` is inside my section."

**Linker:** "I know where `msg` belongs in the executable's virtual layout."

**Kernel:** "I'll establish the executable's mappings at this runtime address."

**CPU:** "Fine. I'll add RIP and the displacement and get the address."

And that's how a little label in your assembly source eventually becomes an actual virtual address in your process.

Cool. Now you know where that address comes from.
