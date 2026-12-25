# 验证记录 (v0.1.0)

## 1. 验证环境

- 日期：2026-12-25
- 操作系统：Windows
- MoonBit：`moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`
- 依赖：`Sam-Hui-dot/moon-sfv@0.1.0`、`moonbitlang/x@0.5.10`
- 已实测后端：`--target js`（Node.js）、`--target wasm-gc`（moonrun）
- 说明：本地 Windows 环境未安装 C 编译器，故本机以 `--target js` 与 `--target wasm-gc` 实测；GitHub Actions CI（Linux）同步配置 `--target native` 与 `--target js` 自动构建验证。

## 2. 自动化测试结果

- `moon fmt --check`：通过
- `moon test --target js`：**26 passed, 0 failed**（覆盖 C01–C32 全部用例组及 RFC 9211 §3 示例）
- `moon test --target wasm-gc`：**26 passed, 0 failed**

## 3. CLI 与独立库消费一致性验证

对比 `_build/js/debug/build/cmd/main/main.js`（CLI）与 `_build/js/debug/build/examples/consumer/consumer.js`（独立下游库调用）：

| 样例 | 退出码 | JSON 输出字节级一致 | 隐私检查 |
|---|---|---|---|
| `fixtures/multi.txt` | `0` | 通过 | 无泄漏 |
| `fixtures/revalidate.txt` | `0` | 通过 | 无泄漏 |
| `fixtures/conflict.txt` | `1` | 通过（含 `W_HIT_FWD`） | 无泄漏 |
| `fixtures/private.txt` | `0` | 通过 | `SECRET_001/002/003` 零出现 |
| `fixtures/quoted.txt` | `0` | 通过 | 无泄漏 |
| `fixtures/invalid.txt` | `2` | stderr 输出 `[E_SFV]`，stdout 为空 | 无原始值回显 |
| 不存在文件 | `2` | stderr 输出 `[E_IO]`，无堆栈与路径泄漏 | 无泄漏 |
