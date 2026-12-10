Understanding Your First Assembly File

All right, let's take a closer look at our assembly file.

You've probably noticed that an assembly file isn't just a bunch of CPU instructions. There are strange things like `section`, `global`, labels with colons, and directives such as `db`.

What are all these things? Are they instructions? Does the CPU understand them? Do they become machine code?

Well, not exactly.

Let's take a small example:

```nasm
section .text

global _start

_start:
    mov rax, 1
    mov rdi, 1
    mov rsi, msg
    ...

section .rodata

msg:
    db `hi\n`, 0
```

Looks simple enough, but there's quite a bit happening here.

The first thing you need to understand is that not every line in an assembly file is meant for the CPU.

Some lines are instructions that eventually become machine code. Others are instructions to the assembler itself, telling it how to organize the output.

And then we have labels, which are simply names attached to particular locations.

Let's go through them one by one.

## First, There Are Three Things to Recognize

When reading a NASM assembly file, you'll commonly encounter three things:

1. **Directives** – Tell the assembler how to organize or generate the output.
2. **Labels** – Give names to particular locations in a section.
3. **Instructions** – Actual CPU instructions that get translated into machine code.

Let's start with directives.

## 1. Directives: Talking to the Assembler

Look at this line:

```nasm
section .text
```

What's that?

It's a directive.

In other words, we're not telling the CPU to do anything. We're telling the assembler:

"Hey, from this point onward, put the following contents into a section called `.text`."

What's a section?

Well, remember that our executable contains different kinds of things. We have actual instructions, initialized data, uninitialized data, strings, and so on.

It makes sense to organize these things rather than throw everything into one big pile.

That's what sections are for.

Some common sections you'll encounter are:

| Section | What it contains |
|---|---|
| `.text` | Executable instructions |
| `.rodata` | Read-only data, such as strings |
| `.data` | Initialized global and static data |
| `.bss` | Uninitialized global and static data |

So, when we write:

```nasm
section .text
```

We're selecting the section where the assembler should place the following contents.

And when we write:

```nasm
section .rodata
```

We're switching to another section.

That's all.

One interesting thing: these sections have properties associated with them. In NASM's ELF output format, the standard section names have default attributes.

For example:

- `.text` is allocated, executable, and not writable.
- `.rodata` is allocated, readable, and not writable.
- `.data` is allocated and writable.
- `.bss` is allocated and writable, but doesn't occupy initialized data bytes in the executable file.

The linker eventually groups sections into loadable segments, and the segment permissions determine how the corresponding memory is mapped when the program runs.

So, when we put instructions in `.text`, we're organizing them into a section intended for executable code.

Nice!

## 2. The `global` Directive

Now look at this:

```nasm
global _start
```

What's happening here?

We're telling the assembler that `_start` is a global symbol.

Remember that labels are symbols.

By default, a label can be local to its object file. Making it global allows the linker to resolve it from outside that object file.

Why would we need that?

Well, our linker needs to produce an executable, and that executable needs an entry point.

The entry point is simply the address where execution begins when the kernel starts the program.

In our case, we want that address to be `_start`.

But here's an important distinction.

`global _start` doesn't, by itself, tell the linker that `_start` is the entry point. It makes the symbol globally visible.

We can explicitly tell the linker which symbol to use:

```bash
ld -e _start -o hello hello.o
```

See that `-e`?

That's the linker option for specifying the executable's entry point.

The linker can also determine the entry point through its linker script.

So, these two lines have different responsibilities:

```nasm
global _start
```

"Make `_start` a global symbol."

And:

```bash
ld -e _start
```

"Use `_start` as the executable's entry point."

They're related, but they aren't the same thing.

## 3. Labels: Giving Names to Locations

Now let's look at this:

```nasm
_start:
```

Notice the colon?

That's a label.

A label is simply a name associated with the current location in the section.

For example:

```nasm
section .text

_start:
    mov rax, 1
    syscall

another_location:
    mov rax, 60
    syscall
```

Here, we have two labels:

```text
_start
another_location
```

The assembler records their positions.

Why is that useful?

Imagine having to remember the exact byte offset of every instruction you want to reference.

That would get annoying very quickly.

Instead, you give a location a name and use that name wherever you need it.

For example:

```nasm
jmp another_location
```

The assembler and linker resolve the label reference into the appropriate machine-code address or displacement.

The CPU doesn't understand the name `another_location`. It executes the resulting machine code.

And here's something interesting:

A label doesn't necessarily generate any bytes.

It doesn't reserve memory either.

It simply says:

"The current location has this name."

You could call it:

```nasm
banana:
```

And it would still be a perfectly valid label.

Of course, `_start` is a conventional name for the entry point in Linux assembly programs.

## 4. What About `db`?

Now we've reached something slightly different.

Look at this:

```nasm
section .rodata

msg:
    db `hi\n`, 0
```

We've already seen `section` and labels.

But what is `db`?

`db` stands for **Define Byte**.

It tells the assembler to place the specified byte values into the current section.

In our example:

```nasm
db `hi\n`, 0
```

We're asking it to store:

- The byte representing `h`.
- The byte representing `i`.
- The newline character.
- A null byte at the end.

The resulting bytes are:

```text
68 69 0A 00
```

Let's break that down:

| Hexadecimal | Meaning |
|---|---|
| `68` | `h` |
| `69` | `i` |
| `0A` | Newline |
| `00` | Null byte |

Notice that `db` actually contributes data to the output file.

It isn't a CPU instruction, but it generates bytes.

There are other data-definition directives too:

```nasm
db 10          ; Define byte
dw 1000        ; Define word (2 bytes)
dd 100000      ; Define doubleword (4 bytes)
dq 123456      ; Define quadword (8 bytes)
```

These are useful when defining data directly in assembly.

One small NASM detail: ordinary single-quoted and double-quoted strings are interpreted literally. C-style escape sequences such as `\n` are supported inside backquoted strings.

So:

```nasm
db "hi\n", 0
```

doesn't produce a newline character. The backslash and `n` are treated as ordinary characters.

Instead, use:

```nasm
db `hi\n`, 0
```

Or simply:

```nasm
db 'h', 'i', 10, 0
```

Both produce:

```text
68 69 0A 00
```

## 5. How Do They All Work Together?

All right, let's put everything together.

Consider this:

```nasm
section .text

global _start

_start:
    mov rax, 1
    mov rdi, 1
    ...

section .rodata

msg:
    db `hi\n`, 0
```

When the assembler processes it, something conceptually like this happens:

```text
section .text
    |
    |  Switch to .text
    |
global _start
    |
    |  Make _start globally visible
    |
_start:
    |
    |  Record current .text offset
    |
    mov rax, 1
    |
    |  Generate machine-code bytes
    |
    ...

section .rodata
    |
    |  Switch to .rodata
    |
msg:
    |
    |  Record current .rodata offset
    |
    db `hi\n`, 0
    |
    |  Generate data bytes
```

The assembler keeps track of the locations within each section as it generates bytes.

For example:

```text
.text
--------------------------------
_start = offset 0

    [ instruction bytes ]
    [ instruction bytes ]
    [ instruction bytes ]
    [ instruction bytes ]


.rodata
--------------------------------
msg = offset 0

    68 69 0A 00
```

Notice something?

Both `_start` and `msg` can have an offset of zero.

That's perfectly fine because they're in different sections.

The assembler knows which section each symbol belongs to.

Also, the offsets aren't necessarily a simple count of instructions. Instructions have different encoded sizes, data directives produce different numbers of bytes, and alignment directives can insert padding.

But the fundamental idea is that the assembler tracks where the next piece of output belongs.

## 6. But Are These Actual Virtual Addresses?

Nope! And this is probably the most important thing to understand.

When the assembler records:

```text
_start → offset 0 in .text
msg    → offset 0 in .rodata
```

Those are not runtime virtual addresses.

They're positions within sections of the object file.

The linker comes along later, arranges the sections into the final executable, resolves references between them, and establishes their link-time virtual addresses.

Then, when you execute the program, the kernel loads the executable's segments into your process's virtual address space.

For a PIE executable, the runtime placement can also involve a load bias chosen at execution time.

So the journey looks like this:

```text
Assembly source
      |
      v
Assembler
      |
      |  Section-relative offsets
      |  Symbols
      |  Machine-code bytes
      |  Relocation entries
      |
      v
Object file (.o)
      |
      v
Linker
      |
      |  Arranges sections
      |  Resolves symbols
      |  Creates ELF segments
      |
      v
Executable
      |
      v
Kernel (execve)
      |
      |  Maps loadable segments
      |  Establishes runtime addresses
      |
      v
Running process
```

We'll explore that address-resolution process separately. For now, just remember that a label is not an absolute memory address.

It's a name attached to a location that the assembler and linker can work with.

## Let's Build It

Try putting together a small program yourself.

Save this as `hello.asm`:

```nasm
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
    db `hi\n`, 0
```

Assemble it:

```bash
nasm -f elf64 hello.asm -o hello.o
```

Link it:

```bash
ld -e _start -o hello hello.o
```

Run it:

```bash
./hello
```

You should see:

```text
hi
```

Now, here's something worth trying.

Inspect the object file:

```bash
readelf -SW hello.o
```

Look at the symbols:

```bash
readelf -sW hello.o
```

And inspect the generated machine code:

```bash
objdump -dr -Mintel hello.o
```

You'll be able to see the sections, symbols, instructions, and the references that need to be resolved.

## One Last Thing

When you look at an assembly file, don't assume everything you see is meant for the processor.

The CPU doesn't understand `.text`, `.rodata`, `global`, or your label names.

Those belong to the assembler and linker.

The CPU only understands machine instructions and the bytes they operate on.

So, whenever you see:

```nasm
section .text
```

Think: "I'm selecting a section."

When you see:

```nasm
global _start
```

Think: "I'm exporting a symbol."

When you see:

```nasm
_start:
```

Think: "I'm giving this location a name."

And when you see:

```nasm
mov rax, 1
```

Think: "Now we're actually giving the CPU something to execute."

That's the distinction.

Once you understand it, assembly files become a lot less mysterious.

Cool. Now let's start looking at what actually happens when those instructions reach the CPU.
