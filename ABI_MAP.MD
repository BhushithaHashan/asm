# x86-64 System V ABI: How Functions Talk to Each Other

All right, you've been writing assembly for a while now. You've worked with registers, instructions, the stack, and even made a few system calls.

But let's say you want to write two functions.

One function needs to call another function and pass it some data. How does that work?

For example:

```c
int add(int a, int b)
{
    return a + b;
}

int main(void)
{
    int result = add(10, 20);
    return result;
}
```

Pretty simple, right?

But here's something interesting.

When `main()` calls `add()`, how does `add()` know where to find `10` and `20`?

Does `main()` put them somewhere in memory? Does it use registers? Does it push them onto the stack?

And when `add()` finishes, how does `main()` get the result?

We need some rules.

Imagine if every programmer had their own idea of how functions should exchange data. One programmer puts the first argument in `rax`, another puts it in `rbx`, and somebody else decides to push everything onto the stack.

Nothing would work together!

That's why we have something called an **Application Binary Interface**, or ABI.

For this article, we're going to look at the x86-64 System V ABI, which is the standard ABI used by Linux and several other Unix-like systems running on x86-64.

It defines how functions exchange arguments, return values, use registers, and organize their stack frames.

Let's get into it.

## 1. Passing Arguments: Where Do They Go?

Let's start with something simple:

```c
int add(int a, int b)
{
    return a + b;
}
```

When another function calls `add()`, it needs to somehow pass those two arguments.

Under the System V ABI, integer and pointer arguments are passed using specific registers.

The order is:

| Argument | Register |
|---|---|
| 1st | `rdi` |
| 2nd | `rsi` |
| 3rd | `rdx` |
| 4th | `rcx` |
| 5th | `r8` |
| 6th | `r9` |
| 7th onward | Stack |

So, when calling:

```c
add(10, 20);
```

The caller prepares:

```asm
mov edi, 10
mov esi, 20
call add
```

Notice that we're using `edi` and `esi`, not their full 64-bit versions.

That's perfectly fine because our arguments are `int`, which is a 32-bit type on this platform. The low 32 bits of the corresponding argument registers carry the values.

Now, what's this `call` instruction?

It transfers execution to the function and pushes the return address onto the stack.

The return address is simply the address of the instruction that should execute after the function finishes.

Inside `add()`, the arguments are available through:

```text
edi = 10
esi = 20
```

The function doesn't need to search through memory or ask where the caller put them.

The ABI already tells it where to look.

That's the whole point of having a calling convention.

## 2. What About Floating-Point Arguments?

Okay, so integer arguments use general-purpose registers.

But what happens when we pass floating-point values?

For example:

```c
double calculate(double a, double b)
{
    return a + b;
}
```

Are we going to put these values into `rdi` and `rsi` too?

Nope.

Floating-point arguments use the SSE register family.

Specifically:

| Floating-point argument | Register |
|---|---|
| 1st | `xmm0` |
| 2nd | `xmm1` |
| 3rd | `xmm2` |
| 4th | `xmm3` |
| 5th | `xmm4` |
| 6th | `xmm5` |
| 7th | `xmm6` |
| 8th | `xmm7` |
| 9th onward | Stack |

These registers belong to the SSE/SIMD portion of the processor.

They're not general-purpose integer registers. They're designed for floating-point and vector operations.

So, if we call:

```c
calculate(3.5, 2.5);
```

The caller places the arguments into:

```text
xmm0 = 3.5
xmm1 = 2.5
```

And the function knows exactly where to find them.

### Here's an Interesting Detail

You might be thinking:

"Wait, do we use the integer registers for integer arguments and the XMM registers for floating-point arguments independently?"

Exactly!

The ABI classifies arguments according to their types and assigns registers from the appropriate register sequences.

Consider this function:

```c
void example(double a, int b, double c)
{
    // ...
}
```

Where do the arguments go?

The answer is:

```text
a → xmm0
b → rdi
c → xmm1
```

Notice that `b` is the second argument overall, but it goes into `rdi`, not `rsi`.

Why?

Because the integer and SSE register sequences are maintained independently.

The first floating-point argument uses `xmm0`.

The first integer argument uses `rdi`.

The second floating-point argument uses `xmm1`.

This is a very important distinction.

The argument's position in the function's parameter list isn't necessarily the register number.

### A Small Exception: long double

Now, there's one floating-point type worth mentioning.

On the usual x86-64 System V Linux ABI, `long double` uses the 80-bit x87 extended-precision format, stored in 16 bytes.

Unlike ordinary `float` and `double` arguments, `long double` arguments are passed in memory, typically on the stack.

When a function returns a `long double`, the result is returned in the x87 floating-point register `st0`.

So don't assume every floating-point type goes into an XMM register.

## 3. What Happens When There Are More Than Six Arguments?

Let's go back to integer arguments.

Remember that we have six general-purpose argument registers:

```text
rdi
rsi
rdx
rcx
r8
r9
```

What happens when a function takes eight integer arguments?

For example:

```c
void example(
    int a, int b, int c, int d,
    int e, int f, int g, int h
);
```

We don't have enough integer argument registers for everything.

So what happens to the remaining arguments?

They go onto the stack.

The first six arguments are placed in registers:

```text
rdi = a
rsi = b
rdx = c
rcx = d
r8  = e
r9  = f
```

The remaining arguments are placed in the stack argument area.

For this simple example, the caller prepares:

```text
[rsp]     = g
[rsp+8]   = h
```

Then it executes:

```asm
call example
```

Remember what `call` does?

It pushes the return address onto the stack.

So, when execution enters `example()`, the stack looks like:

```text
Higher addresses
        |
        v

[rsp+16]  = h
[rsp+8]   = g
[rsp]     = return address

        ^
        |
Lower addresses
```

The function can access its additional arguments through the stack.

One important detail: the caller doesn't necessarily execute a series of `push` instructions to pass these arguments. It can reserve the required stack space and write the arguments there.

The ABI specifies the resulting layout and alignment requirements.

Also, remember that integer and floating-point arguments use separate register sequences. The ninth floating-point argument can go onto the stack even if very few integer registers have been used.

Aggregates such as structures introduce additional classification rules, which we'll touch on later.

## 4. Returning Values: How Does the Caller Get the Result?

So far, we've seen how arguments get into a function.

Now what happens when the function finishes?

Let's use our original example:

```c
int add(int a, int b)
{
    return a + b;
}
```

The function needs to return the result to its caller.

Where does it put that result?

For ordinary integer and pointer return values, the ABI uses `rax`.

So, conceptually, the function does:

```asm
mov eax, edi
add eax, esi
ret
```

After the function returns, the caller finds the result in:

```text
rax = 30
```

Simple!

What about floating-point values?

For `float` and `double` return values, the result goes into:

```text
xmm0
```

And some larger return values can use more than one register.

Here's a useful summary:

| Return value | Where it goes |
|---|---|
| Integer | `rax` |
| Pointer | `rax` |
| `float` / `double` | `xmm0` |
| `__int128` | `rax` and `rdx` |
| Two INTEGER-class eightbytes | `rax` and `rdx` |
| Two SSE-class eightbytes | `xmm0` and `xmm1` |
| `long double` | `st0` |

Now, one thing to be careful about: structures and other aggregate types are classified according to their contents and layout. Their return registers aren't determined simply by their total size.

For example, a structure containing two doubles can be returned in `xmm0` and `xmm1`, while a structure containing two integer eightbytes can use `rax` and `rdx`.

But what if the return value is classified as MEMORY?

Let's look at that.

### Returning Large Structures

Imagine we have:

```c
struct Person {
    char name[32];
    int age;
};

struct Person create_person(void)
{
    struct Person p;
    // Fill in p...
    return p;
}
```

This structure is too large for the normal register return mechanism and is classified as MEMORY.

So where does the result go?

The caller allocates space for the returned structure and passes its address as a hidden first argument.

That hidden pointer goes into `rdi`.

The function receives it just like another argument and writes the returned structure into that memory.

Conceptually:

```text
rdi = address of caller-allocated result storage
```

When the function returns, `rax` contains that same pointer.

So the caller already has the result in the memory it allocated.

One interesting consequence: because the hidden pointer occupies `rdi`, the normal arguments shift over by one integer register.

For example, if we had:

```c
struct Person create_person(int age);
```

The arguments would be passed conceptually as:

```text
rdi = pointer to result storage
rsi = age
```

The compiler handles all this for us.

And no, the rule isn't simply "every structure larger than 16 bytes uses a hidden pointer." The ABI uses a classification algorithm. Large aggregates and certain other structures are classified as MEMORY, while many smaller structures can be returned in registers.

## 5. Caller-Saved vs Callee-Saved Registers

Now we're getting into one of the most important parts of the ABI.

Imagine your function has some important data stored in registers.

You call another function.

When that function returns, can you assume your register values are still there?

Not necessarily!

Some registers are allowed to be overwritten by the function you're calling.

Other registers must be preserved.

This is where we get two terms:

- **Caller-saved (volatile) registers**
- **Callee-saved (non-volatile) registers**

Let's understand them.

### Caller-Saved: The Function Can Change Them

These registers are considered temporary from the caller's perspective.

The called function can use them freely, without restoring their previous values.

For general-purpose registers, these are:

```text
rax
rcx
rdx
rsi
rdi
r8
r9
r10
r11
```

And for the XMM registers:

```text
xmm0 - xmm15
```

All sixteen XMM registers are caller-saved under the System V ABI.

Let's say you have this:

```asm
mov rax, 100
call some_function
```

Can you assume `rax` still contains `100` after the function returns?

Absolutely not!

The function might have used `rax` for something else.

Maybe it returned a value in `rax`. Maybe it used it as a temporary register.

The caller has no right to expect its old value to survive.

So, if you need that value after the call, save it yourself.

For example:

```asm
mov r12, 100
call some_function
```

Here, assuming you have preserved the original value of `r12` if required, the called function must leave `r12` unchanged.

We'll get to why in a moment.

### Callee-Saved: The Function Must Preserve Them

These registers are different.

If your function wants to use one of them, it must preserve the original value and restore it before returning.

The general-purpose callee-saved registers are:

```text
rbx
rbp
r12
r13
r14
r15
```

The stack pointer, `rsp`, must also be restored to the expected value before returning.

Imagine the caller has something important in `rbx`:

```asm
mov rbx, 12345
call some_function
```

The caller expects `rbx` to still contain `12345` when the function returns.

So if `some_function` wants to use `rbx`, it must save and restore it.

For example:

```asm
some_function:
    push rbx

    ; Use rbx however we like

    pop rbx
    ret
```

That's the basic idea.

The function saves the original value, uses the register, and restores it before returning.

And that's why they're called callee-saved.

The called function has the responsibility of preserving them.

### A Common Confusion: Windows vs System V

You might find articles saying that `xmm6` through `xmm15` are callee-saved.

That's true for the Microsoft x64 calling convention.

But we're studying System V.

Under System V, all XMM registers are caller-saved.

Don't mix the two conventions!

They are different ABIs, even though both run on x86-64.

## 6. The Stack: What's Actually Stored There?

All right, we've talked about arguments, return values, and register preservation.

But we haven't properly discussed the stack.

You already know that the stack grows downward toward lower virtual addresses.

Functions use it to store things such as:

- Arguments that don't fit in registers.
- Saved registers.
- Local variables.
- Temporary values.
- Alignment padding.
- Return addresses.

Let's understand how this works when one function calls another.

### The `call` Instruction

Suppose we have:

```asm
call my_function
```

What does the processor actually do?

It performs two things:

1. Pushes the address of the next instruction onto the stack.
2. Transfers execution to `my_function`.

So, when `my_function` begins executing, the top of the stack contains the return address.

For example:

```text
Before call:

RSP → [ Existing stack data ]


After call:

RSP → [ Return address ]
      [ Existing stack data ]
```

And when the function eventually executes:

```asm
ret
```

The processor pops that return address and jumps back to it.

That's how a function knows where to return.

### The Function Prologue

When a function begins, it might want to establish its own stack frame.

A common way to do that is:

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

Let's break this down.

**First:**

```asm
push rbp
```

We save the caller's old frame pointer.

**Next:**

```asm
mov rbp, rsp
```

We establish a new frame pointer.

**Then:**

```asm
sub rsp, 32
```

We reserve 32 bytes for local variables or other temporary storage.

Now we have a stack frame that our function can use.

When the function finishes, we reverse those operations:

```asm
mov rsp, rbp
pop rbp
ret
```

We restore the old stack pointer, restore the previous frame pointer, and return to the caller.

One important thing: compilers don't always use `rbp` as a frame pointer. They can use `rsp` directly to access stack locations and use `rbp` as an ordinary callee-saved register.

But this is a useful example for understanding stack frames.

## 7. Stack Alignment: Why Must It Be 16 Bytes?

Now, here's something that confuses a lot of people.

Why does the ABI care about stack alignment?

Why can't we just put data anywhere we want?

Well, modern processors have instructions that work with data requiring particular alignment. The ABI establishes alignment rules so that functions can safely use these instructions and so that different pieces of compiled code agree on the stack layout.

For ordinary function calls, the stack must be 16-byte aligned immediately before executing `call`.

Let's write that:

```text
Before call:

RSP % 16 == 0
```

But here's the interesting part.

The `call` instruction pushes an 8-byte return address.

That means `rsp` decreases by 8.

So when execution enters the called function:

```text
At function entry:

RSP % 16 == 8
```

This is the part you really need to remember.

The caller aligns the stack before calling. The return address changes the alignment when the callee starts.

### Let's Work Through an Example

Suppose we enter a function with:

```text
RSP % 16 = 8
```

Our function begins:

```asm
my_function:
    push rbp
    mov rbp, rsp
    sub rsp, 32
```

What happens?

Initially:

```text
RSP % 16 = 8
```

After:

```asm
push rbp
```

We subtract 8:

```text
RSP % 16 = 0
```

Then:

```asm
sub rsp, 32
```

We subtract a multiple of 16, so the alignment stays:

```text
RSP % 16 = 0
```

Now, we're ready to call another function:

```asm
call another_function
```

Perfect!

Immediately before the call, `rsp` is 16-byte aligned.

The call pushes the return address, and the next function enters with `rsp % 16 == 8`.

That's how the alignment rule works.

And remember, stack-passed vectors with larger alignment requirements can require stricter alignment. But 16 bytes is the ordinary baseline we're dealing with here.

## 8. Let's Put the Stack Layout Together

Now let's visualize a function call.

Suppose the caller has eight integer arguments to pass.

At the call site, the caller has prepared:

```text
Higher addresses
       |
       v

[rsp+8] = argument 8
[rsp]   = argument 7

       |
       v

call my_function
```

The `call` instruction pushes the return address.

Now the called function enters:

```text
Higher addresses
       |
       v

[rsp+16] = argument 8
[rsp+8]  = argument 7
[rsp]    = return address

       |
       v
```

Now suppose the function establishes a frame pointer:

```asm
my_function:
    push rbp
    mov rbp, rsp
    sub rsp, 32
```

The layout becomes:

```text
Higher addresses
       |
       v

[rbp+24] = argument 8
[rbp+16] = argument 7

[rbp+8]  = return address
[rbp]    = previous rbp

[rbp-8]  = local variable
[rbp-16] = local variable
[rbp-24] = temporary storage
[rbp-32] = temporary storage

       |
       v

Lower addresses
```

Notice something important.

The return address is at `[rbp+8]`, and the previous frame pointer is at `[rbp]`.

That's because we pushed the old `rbp` after the call had already pushed the return address.

The exact stack layout depends on the function's prologue, local allocations, alignment, and how the compiler chooses to organize its frame.

But this is the conventional layout when using the frame-pointer prologue shown above.

## 9. One More Interesting Thing: The Red Zone

There's a small feature of the System V ABI worth knowing.

It's called the **red zone**.

The ABI reserves 128 bytes immediately below the current stack pointer for temporary use by a function.

This means a function can sometimes use that memory without explicitly subtracting space from `rsp`.

For example, a simple leaf function that doesn't call another function might use the red zone for temporary values.

Why is that useful?

Because it can avoid extra instructions for adjusting and restoring the stack pointer.

The important rule is that signal and interrupt handlers must not overwrite this area in a way that destroys the function's temporary data.

This is a user-space ABI feature. Kernel code generally disables it, because the kernel has different requirements.

You don't need to use the red zone yourself right now, but it's useful to recognize when looking at compiler-generated assembly.

## 10. Wait, Is This the Same Convention We Use for Syscalls?

No!

And this is especially important because we've been writing Linux assembly and making syscalls.

The System V ABI describes how ordinary functions communicate with one another.

Linux system calls use a different register convention.

Let's compare them.

**Ordinary function call:**

| Purpose | Register |
|---|---|
| 1st argument | `rdi` |
| 2nd argument | `rsi` |
| 3rd argument | `rdx` |
| 4th argument | `rcx` |
| 5th argument | `r8` |
| 6th argument | `r9` |
| Return value | `rax` |

**Linux x86-64 syscall:**

| Purpose | Register |
|---|---|
| System call number | `rax` |
| 1st argument | `rdi` |
| 2nd argument | `rsi` |
| 3rd argument | `rdx` |
| 4th argument | `r10` |
| 5th argument | `r8` |
| 6th argument | `r9` |
| Return value | `rax` |

Notice the fourth argument?

For an ordinary function call, it's in `rcx`.

For a Linux syscall, it's in `r10`.

Why?

Because the x86-64 `syscall` instruction uses `rcx` to store the return instruction pointer and `r11` to store the saved flags.

So the Linux syscall convention uses `r10` instead of `rcx` for the fourth argument.

And that's why you mustn't blindly apply the normal function calling convention to system calls.

They're two different interfaces.

## 11. A Quick Register Cheat Sheet

All right, let's put the important registers together.

**Integer and pointer arguments:**

```text
rdi, rsi, rdx, rcx, r8, r9
```

**Floating-point and vector arguments:**

```text
xmm0 - xmm7
```

**Return values:**

```text
rax             Integer and pointer returns
rax, rdx        Two INTEGER-class return eightbytes
xmm0            Floating-point return
xmm0, xmm1      Two SSE-class return eightbytes
st0             long double return
```

**Caller-saved general-purpose registers:**

```text
rax, rcx, rdx, rsi, rdi
r8, r9, r10, r11
```

**Callee-saved general-purpose registers:**

```text
rbx, rbp, r12, r13, r14, r15
```

**XMM registers:**

```text
xmm0 - xmm15
```

All are caller-saved under System V.

**Stack pointer:**

```text
rsp
```

Must be restored before returning.

**Stack alignment:**

```text
Before call:   RSP % 16 == 0
At entry:      RSP % 16 == 8
```

These are the basic rules you'll use constantly when reading x86-64 assembly.

## One Last Thing

So, what exactly have we learned?

The ABI is essentially an agreement between the caller and the callee.

The caller agrees to put arguments in the appropriate registers or stack locations.

The callee agrees to preserve certain registers, return results in the expected locations, and restore the stack appropriately.

The processor doesn't understand C function arguments or know that `rdi` is supposed to contain the first integer argument.

It simply executes instructions.

The ABI gives compilers and programmers a common set of rules so independently written functions can communicate correctly.

And this is why, when you compile a C program, you'll see the compiler moving values into particular registers before executing `call`, saving some registers in the function prologue, and placing return values in `rax` or `xmm0`.

It's not random.

It's following an agreement.

Cool. Now you know how functions talk to each other.
