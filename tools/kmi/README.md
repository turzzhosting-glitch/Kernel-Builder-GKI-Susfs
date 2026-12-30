# KMI compatibility fix for Neutron Clang (5.10 arm64)

`stack_chk_guard_5.10.patch` changes `arch/arm64/kernel/process.c`:

```c
-#if defined(CONFIG_STACKPROTECTOR) && !defined(CONFIG_STACKPROTECTOR_PER_TASK)
+#if defined(CONFIG_STACKPROTECTOR)
```

## Why
Neutron Clang 24 recognizes `-mstack-protector-guard=sysreg`, so
`CC_HAVE_STACKPROTECTOR_SYSREG` and `CONFIG_STACKPROTECTOR_PER_TASK` become
`y` on 5.10 arm64. That makes the stock `#if` skip:

```c
unsigned long __stack_chk_guard __ro_after_init;
EXPORT_SYMBOL(__stack_chk_guard);
```

Google's `android12-5.10-lts` KMI symbol list still expects
`__stack_chk_guard`, so `build/abi/compare_to_symbol_list` fails with
`Symbols missing from ksymtab: - __stack_chk_guard`. Exporting the symbol
unconditionally when `CONFIG_STACKPROTECTOR` is on keeps the exact stock KMI
symbol list (and vendor module compatibility) with either AOSP Clang or
Neutron Clang.

Patch SHA-256: `4a7f4f7be524fea2af0e30eb1bd7324517f4bb8f89d6e475b0b27d666a39578d`
