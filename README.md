# MoonCacheTrace

**RFC 9211 (`Cache-Status`) 逐层 HTTP 缓存诊断库与命令行工具（纯 MoonBit 实现）**

将一条或多条 HTTP `Cache-Status` 响应头解析为可逐层核对的结构化轨迹，支持冲突检测、敏感字段脱敏、确定性 JSON 输出与 CI 退出码策略。

---

## 快速开始

环境要求：MoonBit (`moonc v1.0.0-rc3` / `moon 0.1.20261218`)、Node.js（用于 `--target js` 运行 CLI；如已安装 C 编译器亦可使用 `--target native`）。

> **后端支持说明**：核心库（`analyze` / `analyze_raw` / `render_*`）已在 `js` 与 `wasm-gc` 上实测通过；命令行工具（要求严格的 `stdout`/`stderr` 分离与单次有界读取）正式支持 **`js`（Node.js）** 与 **`native`** 后端（`moonrun` 的 `wasm-gc` 运行时不提供独立 `stderr` 通道，不作为 CLI 发布目标）。

```powershell
# 运行全量单元测试（JS 与 Wasm-GC 双端）
moon test --target js
moon test --target wasm-gc

# 构建并运行 CLI 示例
moon build --target js
node _build/js/debug/build/cmd/main/main.js inspect fixtures/multi.txt
```

示例输出：

```text
Cache-Status Trace (schema v1, hops=2)
------------------------------------------------------------------------
#1 OriginCache [hit] ttl=120s
#2 CDN [forward] fwd=uri-miss next_status=unknown stored=true
```

---

## 核心场景示例

### 1. 多层缓存与再验证（304 vs 200）

```powershell
node _build/js/debug/build/cmd/main/main.js inspect fixtures/revalidate.txt --status 200 --json
```

输出（退出码 `0`）：

```json
{"schema_version":1,"exit_code":0,"hops":[{"index":1,"name":"Edge","name_kind":"token","action":"forward","hit":null,"reason":"stale","next_status":304,"status_source":"explicit","ttl":null,"stored":null,"collapsed":null,"has_key":false,"has_detail":false,"extensions":[]}],"diagnostics":[]}
```

### 2. 语义冲突拦截（CI 阻断）

```powershell
node _build/js/debug/build/cmd/main/main.js inspect fixtures/conflict.txt --json
```

同一层同时出现 `hit` 与 `fwd=miss`，触发 `W_HIT_FWD` 诊断并返回退出码 **`1`**。

### 3. 敏感字段自动脱敏

```powershell
node _build/js/debug/build/cmd/main/main.js inspect fixtures/private.txt --json
```

`key`、`detail` 以及所有扩展参数仅保留存在性或参数名（`has_key: true`, `has_detail: true`, `extensions: ["x-v"]`），**绝不在 stdout、stderr 或错误消息中回显原始敏感值**。

---

## CLI 参数与退出码

```text
inspect <file> [--status <100..599>] [--json]
```

| 退出码 | 含义 | 输出流约定 |
|---|---|---|
| `0` | 分析通过，无阻断警告（可含非阻断 `info` 提示） | 结果输出到 `stdout`，`stderr` 为空 |
| `1` | 分析完成，触发阻断警告（如 `W_HIT_FWD`、`W_NEEDS_FWD`） | 结果输出到 `stdout`，`stderr` 为空 |
| `2` | 参数错误、文件 IO 失败（`E_IO`）或输入/语法/类型错误（`E_NO_VALUE`/`E_LIMIT`/`E_SFV`/`E_MEMBER`/`E_TYPE`） | 安全错误输出到 `stderr`，`stdout` 为空 |

完整规则与错误码定义见 [docs/rules.md](docs/rules.md)。

---

## 作为 MoonBit 库使用

```moonbit
let res = @moon_cache_trace.analyze(
  ["OriginCache; hit; ttl=120, CDN; fwd=uri-miss; stored"],
  response_status=Some(200),
)
```

独立下游消费示例见 [src/examples/consumer/main.mbt](src/examples/consumer/main.mbt)。

---

## 项目结构

- `src/model`：核心数据结构（`Hop`、`Diagnostic`、`TraceError`、`Report`）
- `src/input`：64 KiB 有界 UTF-8 输入读取与 `Cache-Status:` 多行拆分
- `src/sfv_adapter`：唯一接触 `Sam-Hui-dot/moon-sfv` 的适配层，校验成员类型与 128 层上限
- `src/rules`：RFC 9211 第 2 节语义规则、8 类转发原因、参数类型校验与冲突诊断
- `src/report`：确定性 JSON v1 序列化、终端表格渲染与脱敏格式器
- `src/cmd/main`：命令行入口（`inspect`）
- `src/examples/consumer`：独立库调用方示例（用于验证库与 CLI 输出一致）
- `fixtures/`：离线合成测试样例（不含真实站点或隐私数据）

---

## 验证与许可

- 验证报告与测试记录见 [docs/verification.md](docs/verification.md)
- 第三方依赖与许可清单见 [THIRD_PARTY.md](THIRD_PARTY.md)
- 变更记录见 [CHANGELOG.md](CHANGELOG.md)
- 本项目基于 [MIT License](LICENSE) 开源
