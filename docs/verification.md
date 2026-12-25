# 验证记录 (v0.1.0)

## 1. 验证环境与后端支持边界

- 日期：2026-12-25
- 操作系统：Windows
- MoonBit：`moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`
- 依赖：`Sam-Hui-dot/moon-sfv@0.1.0`、`moonbitlang/x@0.5.10`
- **核心库实测后端**：`--target js`（Node.js）、`--target wasm-gc`（moonrun）
- **CLI 正式支持后端**：`--target js`（Node.js，本机已实测）与 `--target native`（已实现原生 `stderr_native.c` 与有界文件读取，CI Linux 环境自动验证；本机 Windows 未安装 C 编译器，暂未在本机完成 native 构建）
- **说明**：`moonrun` (`wasm-gc`) 运行时不提供独立的 `stderr` 宿主通道，因此 CLI 不承诺 `wasm-gc` 的错误流分离。

## 2. 自动化测试统计口径

- 单元测试函数数：**38 个测试函数**（含 C01–C32 验收矩阵、独立的 9 组 RFC 9211 第 3 节原文示例测试 `src/rfc9211_examples_wbtest.mbt`、多层状态码保守推断测试、`analyze()` 64 KiB 统一边界测试及 `fwd-status` 溢出回归测试）
- `moon fmt --check`：通过
- `moon test --target js`：**38 passed, 0 failed**
- `moon test --target wasm-gc`：**38 passed, 0 failed**
- Linux CI 同步执行 `moon test --target native` 及 JS / Native 双端 CLI 退出码、输出流、脱敏、`--help`/`--version`、重复参数与子命令严格校验。

## 3. CLI 与下游消费一致性验证（JS 端实测）

对比 `_build/js/debug/build/cmd/main/main.js`（CLI）与 `_build/js/debug/build/examples/consumer/consumer.js`（下游库调用，同时已在 `wasm-gc` 验证参数解析）：

| 样例 / 场景 | 退出码 | stdout / stderr 校验 | 隐私与边界检查 |
|---|---|---|---|
| `fixtures/multi.txt` | `0` | stdout 与 consumer 字节一致，stderr 为空 | 无泄漏 |
| `fixtures/revalidate.txt` | `0` | stdout 与 consumer 字节一致，stderr 为空 | 无泄漏 |
| `fixtures/conflict.txt` | `1` | stdout 含 `W_HIT_FWD` 且与 consumer 一致，stderr 为空 | 无泄漏 |
| `fixtures/private.txt` | `0` | stdout 与 consumer 字节一致，stderr 为空 | `SECRET_001/002/003` 零出现 |
| `fixtures/quoted.txt` | `0` | stdout 与 consumer 字节一致，stderr 为空 | 无泄漏 |
| `fixtures/invalid.txt` | `2` | stdout 为空，stderr 输出 `[E_SFV]` | 无原始值回显 |
| 不存在文件 | `2` | stdout 为空，stderr 输出 `[E_IO]` | 无堆栈与路径泄漏 |
| `fwd-status=4294967500` | `2` | stdout 为空，stderr 输出 `[E_TYPE]` | 溢出拦截通过 |
| 65,537 字节超大输入 | `2` | 单次限读（至多 65,537 字节）即拦截，stderr 输出 `[E_LIMIT]` | 拒绝超限输入 |
