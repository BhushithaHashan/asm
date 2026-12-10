# 2.13 A Tour of a Process's Virtual Address Space

All right, we've talked about sections, ELF executables, the linker, and how the kernel loads a program into memory.

But let's take a step back.

When you execute a program, it doesn't just occupy one continuous block of memory. Linux gives each process its own virtual address space, and different regions of that address space serve different purposes.

For example, we have the program's instructions, global variables, dynamically allocated memory, function stacks, shared libraries, and a whole lot of other things.

But where does everything go?

Let's take a look.

## First, What Does a Process's Memory Look Like?

Imagine we execute a simple C program:

```c
#include <stdio.h>
#include <stdlib.h>

int global = 5;
int uninitialized;

int main(void)
{
    int local = 10;
    int *ptr = malloc(sizeof(int));

    *ptr = 20;

    printf("%d\n", *ptr);

    free(ptr);
    return 0;
}
```

We have several different kinds of data here.

- The machine instructions that implement `main()`.
- The global variable `global`.
- The uninitialized global variable `uninitialized`.
- The local variable `local`.
- The dynamically allocated memory obtained through `malloc()`.

Do they all live in the same place?

Nope.

The executable's contents are organized into sections, which the linker arranges into loadable segments. When the kernel loads the executable, those segments become memory mappings in the process's virtual address space.

Other regions, such as the heap and stack, are established and managed as the process runs.

Let's look at the simplified layout.

## 1. The Big Picture

On a typical x86-64 Linux system, a simplified process address space looks something like this:

```text
              LOW VIRTUAL ADDRESSES
                      |
                      v
        +-----------------------------+
        |                             |
        |     Unmapped NULL page      |
        |                             |
        +-----------------------------+
        |                             |
        |          .text              |
        |                             |
        |   Your executable code      |
        |       (r-x)                 |
        +-----------------------------+
        |                             |
        |          .rodata            |
        |                             |
        |    Strings and constants    |
        |       (r--)                  |
        +-----------------------------+
        |                             |
        |          .data              |
        |                             |
        |    Initialized globals      |
        |       (rw-)                 |
        +-----------------------------+
        |                             |
        |          .bss               |
        |                             |
        |    Zero-initialized data    |
        |       (rw-)                 |
        +-----------------------------+
        |                             |
        |           HEAP              |
        |                             |
        |      Grows upward           |
        |          ^                  |
        +-----------------------------+
        |                             |
        |                             |
        |          GAP                |
        |                             |
        |                             |
        +-----------------------------+
        |                             |
        |     mmap() mappings         |
        |                             |
        |   Shared libraries          |
        |   File mappings             |
        |   Anonymous mappings        |
        |                             |
        +-----------------------------+
        |                             |
        |       [vvar] / [vdso]       |
        |                             |
        +-----------------------------+
        |                             |
        |           STACK             |
        |                             |
        |       Grows downward        |
        |             v               |
        |                             |
        +-----------------------------+
        |                             |
        |   HIGH USER ADDRESSES       |
        +-----------------------------+
```

This is a conceptual layout, not a fixed map. The actual arrangement depends on the architecture, executable, ASLR, kernel configuration, and how the process allocates memory.

Also, notice that the `.text`, `.rodata`, `.data`, and `.bss` sections are separate regions in our drawing for educational purposes. In the actual executable, the linker decides how these sections are grouped into loadable segments.

Now let's understand each region.

## 2. The Executable: .text

Let's start with `.text`.

This is where the executable instructions are mapped.

Remember our assembly programs?

```nasm
section .text

_start:
    mov rax, 1
    mov rdi, 1
    syscall
```

These instructions eventually become machine-code bytes in the executable.

When Linux loads the executable, the corresponding loadable segment is mapped into the process's virtual address space with executable permissions.

Typically, it is readable and executable, but not writable.

We represent those permissions as:

```text
r-x
```

Why not writable?

Because we generally don't want an ordinary program's code pages to be freely modified while they're being executed.

This is one of the protections provided by memory permissions.

## 3. Read-Only Data: .rodata

Next, we have `.rodata`.

Remember strings and constants?

For example:

```c
char *message = "Hello World";
```

The string literal is typically placed in a read-only section such as `.rodata`.

In assembly, we might write:

```nasm
section .rodata

msg:
    db `Hello World`, 0
```

The string becomes bytes in the executable, and the linker arranges for those bytes to be included in an appropriate loadable segment.

The resulting memory is typically readable but not writable:

```text
r--
```

Why?

Because the program needs to read the string, but shouldn't normally modify it.

One small distinction: the pointer variable in the C example can live in `.data`, while the actual string literal lives in `.rodata`. They are two different objects.

## 4. Initialized Global Data: .data

Now let's look at `.data`.

Suppose we declare:

```c
int global = 5;
```

This variable has an initial value.

Its initialized data is stored in the executable file and loaded into the process's memory.

That's what `.data` is commonly used for.

In assembly:

```nasm
section .data

global:
    dd 5
```

Here, `dd` reserves and initializes four bytes with the value `5`.

The corresponding memory is normally readable and writable:

```text
rw-
```

Why writable?

Because our program might change the variable:

```c
global = 20;
```

The value stored in memory needs to be updated.

## 5. Uninitialized Global Data: .bss

Next comes `.bss`.

Imagine we declare:

```c
int counter;
```

We haven't explicitly initialized this variable.

For an ordinary global or static variable in C, it is initialized to zero.

But here's an interesting question.

Does the executable file need to contain four zero bytes just to represent this variable?

Nope!

That would be rather wasteful, especially if we had a huge array:

```c
int buffer[1000000];
```

Instead, the executable can describe how much memory is required without storing all those zero bytes in the file.

That's what `.bss` is for.

In assembly:

```nasm
section .bss

buffer:
    resb 1024
```

This reserves 1024 bytes of uninitialized storage.

The section normally has the ELF type `NOBITS`.

That means it contributes to the process's memory image without requiring corresponding initialized bytes in the executable file.

When the executable is loaded, the additional memory is provided as zero-filled memory.

And just like `.data`, `.bss` is normally readable and writable.

```text
rw-
```

So, remember:

| Section | What it contains | Runtime permissions |
|---|---|---|
| `.text` | Instructions | Read + Execute |
| `.rodata` | Constants and strings | Read |
| `.data` | Initialized global/static data | Read + Write |
| `.bss` | Zero-initialized global/static data | Read + Write |

These are conventional arrangements. The actual permissions come from the loadable segments created by the linker.

## 6. The Heap: Where Dynamic Memory Lives

All right, now let's get to something interesting.

Suppose we don't know how much memory our program will need until it actually runs.

For example:

```c
int *numbers = malloc(100 * sizeof(int));
```

We want memory for 100 integers.

Where does that memory come from?

The heap!

The heap is the region traditionally used for dynamic memory allocation.

Unlike `.data` and `.bss`, which are established as part of loading the executable, heap memory can grow as the program requests more memory.

On Linux, one mechanism used to manage the traditional heap is called `brk()`.

The `brk()` system call allows a process to adjust its **program break**, which marks the end of the traditional heap.

Let's visualize it:

```text
          HIGHER ADDRESSES
                  |
                  |
                  |
          +---------------+
          |               |
          |     HEAP      |
          |               |
          +---------------+
          |               |
          | Program break |  <-- brk
          +---------------+
          |               |
          |     .bss      |
          +---------------+
          |     .data     |
          +---------------+
          |     .text     |
          +---------------+
                  |
                  |
          LOWER ADDRESSES
```

When the program needs more heap space through `brk()`, the program break can move toward higher addresses.

When it needs less, it can move downward.

So the traditional heap grows upward.

But there's something important here.

### Does malloc Always Use brk()?

No!

The C library's memory allocator can obtain memory using both `brk()` and `mmap()`.

For example, smaller allocations may be served from memory the allocator already manages or obtains through the traditional heap.

Larger allocations may be obtained through separate anonymous `mmap()` mappings.

So don't assume every call to `malloc()` moves the program break.

Also, `free()` doesn't necessarily return memory to the operating system immediately. The allocator may keep it for future allocations.

That's an important distinction between the C memory allocator and the kernel's virtual memory management.

## 7. The mmap Region: More Than Just the Heap

We've talked about `brk()`, but Linux has another extremely important memory-management mechanism:

```c
mmap()
```

With `mmap()`, a process can request memory mappings in its virtual address space.

For example:

```c
void *memory = mmap(
    NULL,
    4096,
    PROT_READ | PROT_WRITE,
    MAP_PRIVATE | MAP_ANONYMOUS,
    -1,
    0
);
```

This requests an anonymous, readable and writable mapping of 4096 bytes.

Notice that we're passing `NULL` as the requested address.

We're essentially telling the kernel:

"Choose a suitable virtual address for this mapping."

The kernel establishes the mapping at an available location.

So what is this mmap region used for?

Several things:

- Shared libraries such as `libc.so`.
- Anonymous memory mappings.
- File-backed mappings.
- Large memory allocations.
- Other regions requested by applications and runtime libraries.

This is why the space between the traditional heap and stack isn't simply empty.

There can be a lot of mappings there.

And unlike the traditional `brk()` heap, these mappings don't all grow upward together as one continuous region. They are individual virtual memory areas managed by the kernel.

## 8. The Stack: Where Function Calls Happen

Now let's move toward the higher addresses.

Here we find the stack.

We've already talked about function calls, local variables, return addresses, and stack frames.

Remember this C function?

```c
int add(int a, int b)
{
    int result = a + b;
    return result;
}
```

When `add()` executes, it needs somewhere to maintain its execution state.

The stack is one of the main places used for that.

It commonly contains:

- Return addresses.
- Saved registers.
- Local variables.
- Temporary values.
- Stack-passed function arguments.

On x86-64, the stack normally grows downward, toward lower virtual addresses.

Let's see what that means.

Suppose our stack pointer currently contains:

```text
RSP = 0x7fffffffe000
```

We execute:

```asm
push rax
```

The CPU performs the equivalent of:

```text
RSP = RSP - 8
[RSP] = RAX
```

Now:

```text
RSP = 0x7fffffffdff8
```

Notice that the address became smaller.

That's why we say the stack grows downward.

And what happens with `pop`?

It reads the value at the current stack pointer and increments `RSP` by eight bytes.

So:

```text
push → RSP decreases
pop  → RSP increases
```

Simple!

### What About Function Calls?

Remember the `call` instruction?

When we execute:

```asm
call my_function
```

The processor pushes the return address onto the stack and transfers execution to the function.

Inside the function, we may also save registers and reserve space for local variables.

For example:

```asm
my_function:
    push rbp
    mov rbp, rsp
    sub rsp, 32

    ; Function body

    mov rsp, rbp
    pop rbp
    ret
```

This establishes a conventional stack frame.

The stack might look like this:

```text
       HIGHER ADDRESSES
                |
                v

       +------------------+
       |  Function args   |
       +------------------+
       |  Return address  |
       +------------------+
       |  Saved old RBP   |  <-- [RBP]
       +------------------+
       |  Local variable  |  <-- [RBP-8]
       +------------------+
       |  Local variable  |  <-- [RBP-16]
       +------------------+
       |  Temporary data  |
       +------------------+
                ^
                |
               RSP

       LOWER ADDRESSES
```

Notice that `RSP` and `RBP` have different responsibilities.

`RSP` is the current stack pointer. It tracks the current top of the stack.

`RBP` is commonly used as a frame pointer. In this particular prologue, it points to the saved previous frame pointer.

The return address is at `[rbp+8]`, and local variables can be accessed through negative offsets such as `[rbp-8]`.

One important detail: not every function uses `RBP` as a frame pointer. Optimized compilers frequently omit the frame pointer and use `RSP` directly.

So don't assume `RBP` always points to a particular location in every running function.

### Where Does the Initial Stack Come From?

There's one more interesting thing.

When the kernel starts a new executable, it doesn't simply create an empty stack.

It prepares an initial stack containing information such as:

- `argc` — number of command-line arguments.
- `argv` — command-line arguments.
- `envp` — environment variables.
- `auxv` — auxiliary information provided by the kernel.

This is how a program can access its command-line arguments and environment when it starts.

For example:

```c
int main(int argc, char *argv[], char *envp[])
```

Those arguments and environment values have already been prepared as part of process startup.

Pretty neat, isn't it?

## 9. What About the Space Between the Heap and Stack?

Now, look at the original diagram again.

There's a large gap between the heap and stack.

Why?

Because the process needs room for future memory mappings.

The heap may grow upward, while the stack may grow downward.

Linux also needs room for shared libraries, anonymous mappings, and other allocations.

Rather than reserving one enormous physical block of memory for everything, the kernel manages virtual memory regions independently.

A process might have mappings like this:

```text
        HIGHER ADDRESSES

        +------------------+
        |      Stack       |
        +------------------+
        |      vDSO        |
        +------------------+
        |      vvar        |
        +------------------+
        |                  |
        | Shared libraries |
        |                  |
        +------------------+
        |                  |
        | Anonymous mmap   |
        |                  |
        +------------------+
        |                  |
        |       Gap        |
        |                  |
        +------------------+
        |       Heap       |
        +------------------+
        |   .data / .bss   |
        +------------------+
        |   .text / rodata |
        +------------------+

        LOWER ADDRESSES
```

This is still simplified, but it gives you a better picture of how the process's address space is organized.

Also, the stack and heap don't actually grow until they collide in the ordinary case. Linux manages mappings, address-space limits, and allocation failures along the way.

## 10. Let's Actually See Our Process's Memory

Enough theory.

Linux gives us a very useful interface for inspecting a process's virtual memory mappings.

It's called:

```text
/proc/<pid>/maps
```

For example:

```bash
cat /proc/self/maps
```

Or, for another process:

```bash
cat /proc/1234/maps
```

You'll see something similar to:

```text
555555554000-555555555000 r--p ... /home/user/program
555555555000-555555556000 r-xp ... /home/user/program
555555556000-555555557000 r--p ... /home/user/program
555555557000-555555558000 rw-p ... /home/user/program

555555558000-555555579000 rw-p ... [heap]

7ffff7c00000-7ffff7e00000 r-xp ... /lib/.../libc.so.6

7ffff7ffd000-7ffff7fff000 r-xp ... [vdso]

7ffffffdd000-7ffffffff000 rw-p ... [stack]
```

The addresses here are illustrative.

Let's understand the permissions:

```text
r = Read
w = Write
x = Execute
p = Private mapping
s = Shared mapping
```

And notice these labels:

```text
[heap]
[stack]
[vdso]
```

Linux provides these names in `/proc/<pid>/maps` to help identify certain mappings.

For example:

- `[heap]` identifies the traditional process heap.
- `[stack]` identifies the initial thread's stack.
- `[vdso]` identifies the virtual dynamically linked shared object provided by the kernel.

You can also inspect the more detailed memory information using:

```bash
cat /proc/self/smaps
```

This shows additional information about each mapping, including memory usage and protection flags.

Try running these commands on your own programs.

You'll start seeing how the neat diagram we've been drawing translates into actual virtual memory mappings.

## One Last Thing

Let's put everything together.

A process doesn't have just one giant memory block where everything is thrown together.

Linux manages different virtual memory regions for different purposes.

The executable's instructions and global data are mapped from its loadable ELF segments.

The traditional heap provides space for dynamic allocation and can grow through `brk()`.

Other allocations, shared libraries, and file mappings can occupy separate regions established through `mmap()`.

The stack holds function-call state, return addresses, local variables, and other temporary execution data. On x86-64, it normally grows toward lower addresses.

And remember that all these addresses are **virtual addresses**. They don't tell you where the corresponding data sits in physical RAM. The processor's MMU and the page tables handle that translation.

So, whenever you see a process memory diagram, don't think of it as one big physical chunk of RAM divided into neat sections.

Think of it as a virtual address space containing different mappings, each with its own purpose, permissions, and backing.

Cool.
