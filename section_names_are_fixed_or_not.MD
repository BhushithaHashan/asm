# Are `.text`, `.data`, and `.bss` Special?

Here's something I've been wondering about.

Why do we always write:

```nasm
section .text
section .rodata
section .data
section .bss
```

Why these names?

Does the CPU know what `.text` means? Does the kernel specifically look for a section called `.text` and decide to make it executable?

What if I write:

```nasm
section .banana
```

Will Linux refuse to run my program?

Well, no. You can use your own section names.

But there's something interesting going on here. NASM recognizes certain standard section names and gives them default properties. The linker also uses section names and attributes when arranging the executable.

Let's look at what's actually happening.

## First, Section Names Are Not Magic

Remember what we discussed earlier?

An assembly file isn't just a collection of CPU instructions. We organize the contents into sections so the assembler and linker know how different parts of the program should be handled.

For example:

```nasm
section .text

_start:
    mov rax, 1
    syscall


section .rodata

msg:
    db `hello`, 0
```

We put our instructions into `.text` and our string into `.rodata`.

But why those names?

They're simply widely used conventions.

NASM recognizes these standard names and assigns default properties to them when generating ELF object files.

For example:

| Section | NASM default properties |
|---|---|
| `.text` | Allocated, executable, non-writable, `PROGBITS`, alignment 16 |
| `.rodata` | Allocated, non-executable, non-writable, `PROGBITS`, alignment 4 |
| `.data` | Allocated, non-executable, writable, `PROGBITS`, alignment 4 |
| `.bss` | Allocated, non-executable, writable, `NOBITS`, alignment 4 |

Notice that these aren't just names.

NASM associates certain attributes with each of them.

Let's understand what those attributes mean.

## What Are These Properties?

When defining an ELF section in NASM, we can specify several properties.

For example:

```nasm
section .text progbits alloc exec nowrite align=16
```

Let's break that down.

**`progbits`**

This means the section contains actual data stored in the object file.

For example, machine instructions in `.text` or initialized variables in `.data`.

**`nobits`**

This is a little different.

It means the section occupies space in memory but doesn't have corresponding initialized contents stored in the object file.

This is commonly used for `.bss`.

We'll come back to it.

**`alloc`**

This tells the linker that the section should be allocated in memory when the program runs.

A section without this property is generally not part of the process's runtime memory image.

For example, sections containing debugging information don't normally need to be loaded into the running process.

**`exec`**

This indicates that the section should contain executable code and requests executable memory permissions.

**`nowrite`**

This indicates that the section shouldn't be writable when loaded.

**`write`**

This indicates that the section should be writable when loaded.

**`align=16`**

This specifies the section's alignment requirement.

In this example, the section should begin at an address aligned to 16 bytes.

Alignment is important because processors and the compiler may benefit from data and instructions being placed at suitable boundaries.

Now, there's something important to understand here.

These are section properties in the ELF object file. They don't directly create page-table entries or tell the CPU what to do.

The linker uses them when arranging the output, and the resulting ELF program headers describe the permissions of the loadable segments.

The kernel uses those program headers when mapping the executable.

## What About `.bss`? Why Is It NOBITS?

Let's take a quick look at `.bss`, because it's a particularly interesting example.

Imagine you have:

```c
int counter;
```

This is an uninitialized global variable.

It needs memory when the program runs, but there's no reason to store thousands of zero bytes inside the executable file just to represent an array that starts out as zero.

That's where `.bss` comes in.

In NASM, we can write:

```nasm
section .bss

buffer:
    resb 1024
```

This reserves 1024 bytes.

But because the section is `NOBITS`, those 1024 bytes don't need corresponding initialized data in the executable file.

The section still has a size, and the runtime memory image must provide the requested space, initially zero-filled.

That's the important distinction:

```text
.data

Actual initialized bytes are stored in the file.


.bss

Memory space is reserved.
Initial data bytes don't need to be stored in the file.
```

Pretty convenient, isn't it?

## So What Happens If I Use a Different Name?

Now let's get back to our original question.

What if we write:

```nasm
section .banana
```

What properties does it get?

Well, NASM has a default for section names it doesn't recognize.

For the ELF output format, an unknown section name defaults to:

```nasm
section other progbits alloc noexec nowrite align=1
```

So, when you write:

```nasm
section .banana

my_data:
    db 10, 20, 30
```

NASM treats `.banana` using those default properties.

It is an allocated, non-executable, non-writable section containing actual bytes, with an alignment of one byte.

In other words, it's effectively intended as read-only data.

You can inspect this yourself.

Save the following as `test.asm`:

```nasm
section .text

global _start

_start:
    mov eax, 60
    xor edi, edi
    syscall


section .banana

my_data:
    db 10, 20, 30
```

Assemble it:

```bash
nasm -f elf64 test.asm -o test.o
```

Now inspect its sections:

```bash
readelf -SW test.o
```

Look for `.banana`.

You'll see its type, flags, size, and alignment.

You should find that it has `PROGBITS` type and the `A` allocation flag, but not the `W` or `X` flags.

That's NASM applying its default properties.

## We Can Specify Our Own Properties Too!

Now, here's the fun part.

We're not restricted to the defaults.

We can explicitly define the properties of our custom section.

For example:

```nasm
section .my_stuff progbits alloc exec nowrite align=16
```

What have we done?

We've created a section called `.my_stuff` with the same main properties as the standard `.text` section:

- It is allocated.
- It is executable.
- It is not writable.
- It contains actual bytes in the object file.
- It has 16-byte alignment.

The name is different, but the section attributes are similar.

We could also write:

```nasm
section .my_stuff progbits alloc write nowrite noexec align=4
```

Although specifying both `write` and `nowrite` would be contradictory, so don't do that!

Instead, for ordinary writable data:

```nasm
section .my_stuff progbits alloc noexec write align=4
```

And if we really wanted writable executable memory:

```nasm
section .my_stuff progbits alloc exec write align=16
```

That last one requests a section that is both writable and executable.

Be careful with that combination. Writable-and-executable memory is generally discouraged because it weakens memory-protection boundaries and can make certain exploitation techniques easier.

The important point is that the section name doesn't prevent us from specifying its properties.

We can use a custom name and explicitly describe what kind of section we want.

## Who Actually Cares About These Names?

All right, we've established that the names are conventions and that we can specify our own attributes.

But let's look at the whole pipeline.

There are three important participants here:

**1. The Assembler (NASM)**

NASM recognizes the standard names and assigns their default properties.

For example:

```nasm
section .text
```

Gets executable, non-writable defaults.

But:

```nasm
section .banana
```

Gets the default properties for an unrecognized section.

You can override these properties yourself.

**2. The Linker (`ld`)**

Now things get a little more interesting.

The linker doesn't simply ignore section names.

It uses linker scripts to decide how input sections should be arranged into output sections and segments.

For example, a typical linker script might contain rules conceptually like:

```ld
.text :
{
    *(.text)
}

.rodata :
{
    *(.rodata)
}

.data :
{
    *(.data)
}

.bss :
{
    *(.bss)
}
```

See what's happening?

The linker is explicitly looking for section names.

So, if you create a section called `.banana`, a linker script that only matches `.text`, `.rodata`, `.data`, and `.bss` won't necessarily place `.banana` where you expect.

GNU `ld` normally handles such unmatched sections as **orphan sections**. It can create an output section for them and place them according to its orphan-section handling rules, which consider attributes such as whether the section is executable, writable, or allocatable.

You can also explicitly tell the linker where your custom section belongs by modifying the linker script.

So, both the section name and its attributes can matter to the linker.

**3. The Kernel**

Now, what about the kernel?

Does it look for `.text` or `.banana`?

No.

When Linux loads an ELF executable, it uses the ELF program headers, particularly the `PT_LOAD` entries, to establish the memory mappings.

These program headers contain information about the loadable segments and their permissions.

For example, you'll encounter flags such as:

```text
PF_R = Read
PF_W = Write
PF_X = Execute
```

The kernel uses these permissions when establishing the corresponding mappings.

It doesn't need to look at a section called `.text` and decide that it should be executable.

The linker has already arranged the loadable segments and their permissions.

And one more detail: the section names aren't necessarily removed from the executable. They can remain in its section-header table. The point is that the kernel's normal ELF loading process doesn't use those names to decide where the program's code and data should be mapped.

## Let's See It in Practice

I want you to try something.

Create a file called `sections.asm`:

```nasm
section .text

global _start

_start:
    mov eax, 60
    xor edi, edi
    syscall


section .banana progbits alloc exec nowrite align=16

some_code:
    nop
    nop
    nop


section .fruits progbits alloc noexec nowrite align=4

some_data:
    db 10, 20, 30
```

Assemble it:

```bash
nasm -f elf64 sections.asm -o sections.o
```

Now inspect the sections:

```bash
readelf -SW sections.o
```

Look at the flags.

You'll see that `.banana` has the allocation and executable flags, whereas `.fruits` has the allocation flag but neither the writable nor executable flag.

Now link the program:

```bash
ld -e _start -o sections sections.o
```

And inspect the program headers:

```bash
readelf -lW sections
```

You can also examine which output sections belong to which loadable segments.

The exact grouping and placement depend on the linker script and the linker's handling of custom sections.

This is where you can really see the difference between sections and segments.

Sections are the organizational units in the ELF file.

Segments describe what the loader needs to map into memory.

And the kernel ultimately works with those segments.

## One Last Thing

So, are `.text`, `.rodata`, `.data`, and `.bss` mandatory names?

Nope.

They're conventional names, but they're useful conventions because NASM gives them sensible default attributes and common linker scripts know how to arrange them.

You can create:

```nasm
section .banana
```

Or:

```nasm
section .my_code progbits alloc exec nowrite align=16
```

Or pretty much any valid custom section name.

Just remember that the assembler, linker, and kernel have different responsibilities.

**NASM** uses familiar section names to select default properties.

**The linker** uses section names, attributes, and linker scripts to arrange sections into output sections and loadable segments.

**The kernel** uses ELF program headers to establish the actual memory mappings and permissions.

The names are useful, but they're not magic.

Cool. Now you know why you don't have to call everything `.text`!
