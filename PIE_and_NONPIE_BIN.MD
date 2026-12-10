#  PIE vs Non-PIE: Does Your Program Move in Memory?

All right, we've talked about how the assembler generates object files, how the linker arranges sections, and how the kernel eventually loads an executable into a process's virtual address space.

But here's something interesting.

What happens if you execute the same program several times?

Does it always get loaded at the same virtual address? Or does Linux move it somewhere else every time?

Well, that depends on something called **PIE**.

You've probably seen the terms *PIE* and *non-PIE* while reading about Linux binaries, compiling programs, or looking at ELF headers.

Let's understand what they actually mean.

## First, What's the Problem?

Imagine we have an executable called `hello`.

When the linker creates this executable, it establishes a virtual memory layout for its sections.

For example, on a typical x86-64 Linux system, a traditional executable might have a layout starting around:

```text
0x400000    .text
0x401000    .rodata
0x402000    .data
```

These are illustrative link-time virtual addresses.

Now, imagine the kernel loads the executable.

It maps the executable's loadable segments into the process's virtual address space using the addresses specified by the ELF layout.

You execute the program again.

And again.

The main executable's segments normally appear at those same addresses.

Why?

Because this is a traditional **non-PIE executable**.

The linker has created an executable that expects to be loaded at a particular virtual address.

The kernel doesn't randomly relocate the entire executable somewhere else.

Now, why would that be a problem?

Think about security.

If an attacker knows that a particular function or instruction sequence always lives at the same virtual address, predicting its location becomes easier.

This is one of the problems Address Space Layout Randomization (ASLR) attempts to address.

And that's where PIE comes in.

## What Is PIE?

PIE stands for **Position Independent Executable**.

The name is pretty descriptive.

It means the executable is designed so that it can be loaded at different virtual addresses without breaking its internal references.

Instead of relying on one fixed runtime location, the executable can be relocated as a whole.

For example, imagine the linker establishes this layout:

```text
.text   = 0x1000
.rodata = 0x2000
.data   = 0x3000
```

These are link-time virtual addresses within the executable's layout.

Now, suppose the kernel chooses a runtime load bias of:

```text
0x555555554000
```

The actual runtime addresses become:

```text
.text:

0x555555554000 + 0x1000
= 0x555555555000


.rodata:

0x555555554000 + 0x2000
= 0x555555556000


.data:

0x555555554000 + 0x3000
= 0x555555557000
```

Everything moves together.

The relative layout stays intact, but the absolute runtime addresses change.

Next time you execute the program, the kernel can choose another load bias.

For example:

```text
First execution:

Load bias = 0x555555554000

Second execution:

Load bias = 0x563a81200000
```

Same executable. Different runtime addresses.

That's the basic idea behind PIE.

## Non-PIE vs PIE

Let's put the two side by side.

| | Non-PIE | PIE |
|---|---|---|
| Typical ELF type | `ET_EXEC` | `ET_DYN` |
| Link-time layout | Fixed virtual addresses | Relocatable layout |
| Runtime placement | Normally fixed | Can be randomized |
| ASLR of main executable | Normally not relocated | Supported |
| Typical x86-64 GNU ld base | `0x400000` | Often starts with a low `p_vaddr`, such as `0` |
| Purpose | Position-dependent executable | Position-independent executable |

One important detail: `ET_DYN` is also used for shared libraries. So seeing `ET_DYN` alone doesn't prove that a file is a PIE executable. Other ELF information helps distinguish them.

Also, `0x400000` is a common default for traditional x86-64 GNU linker layouts, not a universal address required by Linux.

## But How Does This Affect the Actual Instructions?

Now we're getting to the interesting part.

Remember our previous example?

We wanted to load the address of a string into `rsi`.

We wrote:

```nasm
lea rsi, [rel msg]
```

This uses RIP-relative addressing.

The CPU calculates:

```text
Target address = Next RIP + displacement
```

The linker resolves the displacement, and the instruction can still work when the entire executable moves because the distance between the instruction and `msg` remains the same.

But what if we use an absolute address instead?

For example:

```nasm
mov rsi, msg
```

In NASM, this asks the assembler to put the address represented by `msg` directly into the register as an immediate value.

For a traditional non-PIE executable, the linker can resolve that address to a fixed virtual address.

Conceptually, the resulting instruction could look like:

```nasm
mov rsi, 0x401000
```

Now there's a problem.

What happens if the executable gets moved to another location?

The instruction still contains:

```text
0x401000
```

It doesn't automatically become:

```text
0x555555555000
```

The instruction contains an absolute address.

Moving the executable without adjusting that reference would break it.

This is why position-independent code uses addressing mechanisms such as RIP-relative addressing and, where necessary, the Global Offset Table (GOT) and dynamic relocations.

For example:

```nasm
lea rsi, [rel msg]
```

The instruction contains a relative displacement rather than the absolute address of `msg`.

When the executable moves, both the instruction and its target move together.

The relative displacement remains valid.

**That's the fundamental difference in how the two approaches handle addresses.**

One important correction, though: a non-PIE executable can also use RIP-relative addressing. PIE doesn't automatically mean every instruction is relative, and non-PIE doesn't automatically mean every instruction contains an absolute address. The executable's position dependency and the addressing mode used by an individual instruction are related, but they're not the same thing.

## What About the Size of These Instructions?

You might have heard that absolute addressing can sometimes produce shorter instructions.

Let's look at our two examples:

```nasm
mov rsi, 0x401000
```

And:

```nasm
lea rsi, [rel msg]
```

On x86-64, `mov rsi, imm64` normally takes 10 bytes because it encodes a 64-bit immediate.

A RIP-relative `lea rsi, [rel msg]` normally takes 7 bytes because it uses a 32-bit displacement.

There are other encoding possibilities too. For example:

```nasm
mov esi, 0x401000
```

takes 5 bytes because writing to `esi` zero-extends the value into `rsi`. This works for an address that fits in the low 32 bits, but it is not the same instruction as `mov rsi, imm64`.

So don't assume absolute addressing is always shorter or faster. The actual encoding depends on the instruction and operands.

## Let's Look at Our `sys_write` Program

Remember the little program we've been building?

Suppose we have:

```nasm
section .text
global _start

_start:
    mov rax, 1
    mov rdi, 1
    mov rsi, msg
    mov rdx, 3
    syscall

    mov rax, 60
    xor rdi, rdi
    syscall

section .rodata

msg:
    db `hi\n`, 0
```

Now, let's assemble it:

```bash
nasm -f elf64 sys_write.asm -o sys_write.o
```

And link it:

```bash
ld sys_write.o -o sys_write
```

With GNU `ld`, this normally produces a non-PIE executable unless you've requested otherwise.

Why?

Because GNU `ld` uses position-dependent executables by default.

We can check what we actually got:

```bash
readelf -h sys_write | grep Type
```

You should see something like:

```text
Type: EXEC (Executable file)
```

That's an `ET_EXEC` executable.

Now inspect its loadable segments:

```bash
readelf -lW sys_write
```

You'll see entries named `LOAD`.

For a typical x86-64 GNU linker layout, the first loadable segment starts around:

```text
VirtAddr: 0x400000
```

The executable has been linked with a fixed virtual address layout.

When Linux executes it, those segments are normally mapped at the addresses specified by the executable.

Even with ASLR enabled, the main `ET_EXEC` image isn't normally relocated as a whole.

The stack, shared libraries, and other memory regions can still be randomized.

## What If We Want a PIE Executable?

Now let's try something different.

Our assembly program uses:

```nasm
lea rsi, [rel msg]
```

This is useful because it generates a position-relative reference to our string.

We can assemble it:

```bash
nasm -f elf64 sys_write.asm -o sys_write.o
```

And ask the linker to produce a PIE executable:

```bash
ld -pie -e _start -o sys_write_pie sys_write.o
```

Assuming the object file contains only suitable relocations, the linker can produce a position-independent executable.

Let's inspect it:

```bash
readelf -h sys_write_pie | grep Type
```

We should see:

```text
Type: DYN (Shared object file)
```

That's the ELF type used for PIE executables too.

Now inspect the loadable segments:

```bash
readelf -lW sys_write_pie
```

You may see a layout whose first loadable segment has a link-time virtual address of `0x0`.

Other segments have addresses relative to that layout.

At runtime, Linux can choose a load bias and map the executable at a randomized location.

The important part is that the executable's internal relative references remain valid.

One warning: simply adding `-pie` doesn't magically convert arbitrary assembly into position-independent code. If your assembly contains absolute references that require runtime relocations, the linker may reject them or require relocations that are undesirable in executable code. That's why we're using `[rel msg]` in this example.

## What If We Run Both Programs?

Now comes the fun part.

Run the non-PIE executable and inspect its mappings.

One way is to temporarily make the program wait so you can inspect it while it's running.

For example:

```bash
cat /proc/<pid>/maps
```

You might see:

```text
00400000-00401000 r--p ... /path/sys_write
00401000-00402000 r-xp ... /path/sys_write
00402000-00403000 r--p ... /path/sys_write
```

Execute the same non-PIE program again.

The main executable will normally appear at the same virtual addresses.

Now do the same with the PIE executable.

You might see:

```text
555555554000-555555555000 r--p ... /path/sys_write_pie
555555555000-555555556000 r-xp ... /path/sys_write_pie
555555556000-555555557000 r--p ... /path/sys_write_pie
```

Run it again.

You might see:

```text
563a81200000-563a81201000 r--p ... /path/sys_write_pie
563a81201000-563a81202000 r-xp ... /path/sys_write_pie
563a81202000-563a81203000 r--p ... /path/sys_write_pie
```

The exact addresses depend on your system, architecture, and ASLR configuration.

But notice the difference?

The non-PIE executable has its main image at a fixed location.

The PIE executable can appear at different locations between executions.

And that's exactly what we wanted.

## A Quick Note About Compiler Flags

When writing C programs, you'll often see these options:

**For non-PIE:**

```bash
gcc -fno-pie -no-pie main.c -o main
```

**For PIE:**

```bash
gcc -fPIE -pie main.c -o main
```

The options have different responsibilities:

- `-fno-pie` and `-fPIE` control how the compiler generates code.
- `-no-pie` and `-pie` control what kind of executable the linker produces.

When writing NASM assembly, you don't use GCC's `-fPIE` to change how your instructions are generated. You write the appropriate position-independent addressing yourself, such as:

```nasm
lea rsi, [rel msg]
```

And then use the appropriate linker option.

## One Last Thing

Let's put everything together.

A non-PIE executable is linked for a particular virtual address layout. On a typical x86-64 Linux system using GNU `ld`, that layout commonly starts at `0x400000`.

A PIE executable is designed so that its loadable image can be placed at different virtual addresses. Linux can choose a different load bias when starting the program, allowing ASLR to randomize the executable's location.

And the instructions inside the executable need to be compatible with that movement. That's why RIP-relative addressing, GOT references, and relocations are important.

So remember:

**Non-PIE:** The executable expects its main image to live at its linked virtual addresses.

**PIE:** The executable's layout can be shifted to a different runtime address without breaking its position-independent references.

That's it.

Now you know why the same program can have a completely different address on its next execution.

Cool. Let's move on.
