# MoonCacheTrace

[![CI](https://github.com/a10116546/moon-cache-trace/actions/workflows/ci.yml/badge.svg)](https://github.com/a10116546/moon-cache-trace/actions/workflows/ci.yml)

**RFC 9211 (`Cache-Status`) 逐层 HTTP 缓存诊断库、CLI 与浏览器在线 Playground**

核心解析、建模、规则诊断与报告生成均由 MoonBit 编写（Native 端附带 10 行 C 代码 `stderr_native.c` 用于向标准错误流输出诊断）。

---

[在线演示](https://a10116546.github.io/moon-cache-trace/) · [Mooncakes 包文档](https://mooncakes.io/docs/a10116546/moon-cache-trace) · [作为库使用](#作为-moonbit-库使用)

在演示页选择多层缓存示例，查看每一层的命中和转发原因。再切换到同层冲突示例，查看 `W_HIT_FWD` 诊断及修复建议。

## 从源码运行 CLI

环境要求：MoonBit（`moonc v1.0.0-rc3` / `moon 0.1.20261218`）、Node.js（用于 `--target js` 运行 CLI；具备 C 编译器时可使用 `--target native`）。

```powershell
git clone https://github.com/a10116546/moon-cache-trace.git
cd moon-cache-trace

# 更新索引，运行 JS 和 Wasm-GC 测试
moon update
moon test --target js
moon test --target wasm-gc

# 已配置 C 编译器的环境可额外运行 moon test --target native

# 构建并运行 CLI
moon build --target js
node _build/js/debug/build/cmd/main/main.js inspect fixtures/multi.txt --lang zh
```

> **后端支持说明**：
> - **核心库**（`analyze` / `analyze_raw` / `render_*`）：在 `js`、`wasm-gc`、`native` 三端通过全部 38 项单元测试。
> - **CLI 工具**（要求严格的 `stdout`/`stderr` 分离与单次有界读取）：正式支持 **`js`（Node.js）** 与 **`native`** 后端（`moonrun` 的 `wasm-gc` 运行时不提供独立 `stderr` 通道，不作为 CLI 发布目标）。
> - **在线可视化 Playground**：由 `src/web` 经 `moon build --target js --release` 编译生成，位于 [docs/playground/index.html](docs/playground/index.html)（可直接通过 GitHub Pages `/docs` 部署）。

---

## 典型场景对照

### 1. 多层缓存正常链路（`multi.txt`，退出码 `0`）

不同层分别出现 `hit` 与 `fwd` 完全合法：

```text
Cache-Status 缓存链路诊断 (schema v1，共 2 层)
┌──────────────────────────────────────────┐
│ #1 OriginCache
│ 状态：缓存命中
│ 剩余新鲜时间 (TTL)：120 秒
└──────────────────────────────────────────┘
                     ↓
┌──────────────────────────────────────────┐
│ #2 CDN
│ 状态：已转发请求
│ 转发原因：uri-miss (URI 未命中)
│ 下一跳状态码：未知
│ 是否存储响应：是
└──────────────────────────────────────────┘
诊断结果：无语义冲突。
```

### 2. 同层语义冲突拦截（`conflict.txt`，退出码 `1`）

同一层同时出现 `hit` 与 `fwd=miss` 时触发 `W_HIT_FWD` 并在 CI 中返回退出码 `1`：

```powershell
node _build/js/debug/build/cmd/main/main.js inspect fixtures/conflict.txt --json
```

### 3. 304 再验证与保守状态码推断（`revalidate.txt`，退出码 `0`）

```powershell
node _build/js/debug/build/cmd/main/main.js inspect fixtures/revalidate.txt --status 200 --json
```

- 显式 `fwd-status=304` 优先于外部 `--status 200`（`status_source: "explicit"`）。
- 多层链路中仅**最外层（靠近用户端）**在缺少 `fwd-status` 时可继承外部 `--status`；上游层保持 `unknown`，避免把最终响应状态误判为历史缓存状态。

### 4. 敏感字段自动脱敏（`private.txt`，退出码 `0`）

`key`、`detail` 以及所有扩展参数仅保留存在性或参数名，绝不在 `stdout`、`stderr`、JSON 或 HTML 报告中回显原始敏感值。

---

## CLI 用法与退出码

```text
moon-cache-trace inspect <file> [--status <100..599>] [--json | --html | --lang zh]
moon-cache-trace --help
moon-cache-trace --version
```

| 退出码 | 含义 | 输出流约定 |
|---|---|---|
| `0` | 分析通过，无阻断警告（或 `--help` / `--version`） | 输出至 `stdout`，`stderr` 为空 |
| `1` | 分析完成，触发阻断警告（`W_HIT_FWD`、`W_NEEDS_FWD`） | 输出至 `stdout`，`stderr` 为空 |
| `2` | 参数错误（如重复 `--status`、未知子命令）、文件 IO 失败、超限或语法/类型错误 | 安全错误输出至 `stderr`，`stdout` 为空 |

完整规则与错误码见 [docs/rules.md](docs/rules.md)。

---

## 作为 MoonBit 库使用

在已有 MoonBit 模块的根目录安装依赖。

```sh
moon update
moon add a10116546/moon-cache-trace
```

在可执行包的 `moon.pkg` 中加入以下导入。已有 `import` 块时只需添加其中的一行。

```moonbit
import {
  "a10116546/moon-cache-trace" @mct,
}
```

将以下内容放入该包的 `main.mbt`，在该包目录运行 `moon run . --target js`。输出为两层缓存的 JSON 报告，第一层命中，第二层因 `uri-miss` 转发。

```moonbit
fn main {
  match @mct.analyze(["OriginCache; hit; ttl=120, CDN; fwd=uri-miss; stored"], response_status=Some(200)) {
    Ok(report) => println(@mct.render_json(report))
    Err(err) => println(@mct.render_error(err))
  }
}
```

`analyze()` 与 `analyze_raw()` 均统一执行 **64 KiB UTF-8 字节上限** 与 **128 层上限**。完整独立调用示例见 [src/examples/consumer/main.mbt](src/examples/consumer/main.mbt)。

---

## 适用范围与生态差异

- **支持**：RFC 9211 `Cache-Status` 单行/多行字段、8 类标准转发原因、`fwd-status`（100–599）范围校验、保守状态码推断、语义冲突检测、敏感值脱敏、JSON/终端/中文/HTML 报告与浏览器 Playground。
- **暂不支持**：整包 HAR 解析、厂商私有 `X-Cache` 规则、实时代理抓取。
- **与已有项目差异**：`moonbitstack/moonkart` 聚焦内存缓存淘汰算法，`moonbitstack/moonhttp` 聚焦通用 HTTP 协议构建；本项目专注 **RFC 9211 响应头的逐层语义解释、可审计诊断与脱敏报告**。

---

## 验证与许可

- 验证记录见 [docs/verification.md](docs/verification.md)
- 第三方依赖清单见 [THIRD_PARTY.md](THIRD_PARTY.md)
- 变更记录见 [CHANGELOG.md](CHANGELOG.md)
- 基于 [MIT License](LICENSE) 开源
