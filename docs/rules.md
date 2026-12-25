# MoonCacheTrace 规则与错误码规范

本项目实现 [RFC 9211 (The Cache-Status HTTP Response Header Field)](https://www.rfc-editor.org/rfc/rfc9211.html) 第 2 节的逐层语义解析、诊断与脱敏规则。

## 1. 输入格式约束

- 支持两种输入模式（不可混用）：
  1. 单行或多行纯字段值（每行作为一次列表成员来源，按接收顺序合并）。
  2. 每行均以 `Cache-Status:`（字段名大小写不敏感）开头的重复响应头。
- 单次输入字节上限：`65,536` 字节（64 KiB），超过返回 `E_LIMIT`。
- 缓存层数上限：`128` 层，超过返回 `E_LIMIT`。
- 空文件或仅包含空白字符返回 `E_NO_VALUE`。

## 2. 缓存行为与参数语义

| 参数 | 规范类型 | 说明 |
|---|---|---|
| 成员标识 | Token / String | 缓存节点名称，按从源站到用户端顺序保留，不去重 |
| `hit` | Boolean | 省略值时默认为 `true`；显式 `hit=?0` 记为 `hit=false` 且不推断转发原因 |
| `fwd` | Token | 转发原因：`bypass`、`method`、`uri-miss`、`vary-miss`、`miss`、`request`、`stale`、`partial`；其他 Token 保留并发出非阻断提示 `I_UNKNOWN_FWD` |
| `fwd-status` | Integer (`100..599`) | 下一跳 HTTP 响应状态码（必须在 `100..599` 合法范围内，校验在整数窄化前完成，非法值返回 `E_TYPE`）；仅在 `fwd` 存在时有效。缺失时若外部提供 `--status`，则记为 `status_source = "inherited"`，否则 `status_source = "unknown"` |
| `ttl` | Integer | 剩余生存时间（秒），负数（如 `-412`）和 `0` 均按原值保留，不与缺失混淆 |
| `stored` | Boolean | 转发响应是否被存储，仅在 `fwd` 存在时有效 |
| `collapsed` | Boolean | 是否发生请求合并，仅在 `fwd` 存在时有效；`collapsed=?0` 显式区分于未提供 |
| `key` | String | 缓存键；仅记录参数存在性，**绝不输出原始值** |
| `detail` | String / Token | 附加详情；仅记录参数存在性，**绝不输出原始值** |
| 扩展参数 | 任意合法 SFV 参数 | 仅保留参数名，**绝不输出原始值** |

## 3. 错误码与诊断编号

### 输入与解析错误（退出码 `2`，仅写入 `stderr`）

| 编号 | 含义 |
|---|---|
| `E_IO` | 文件读取失败或路径不存在（不输出堆栈或完整系统路径） |
| `E_NO_VALUE` | 空输入或仅空白 |
| `E_LIMIT` | 超过 64 KiB 输入上限或超过 128 层缓存上限 |
| `E_SFV` | 结构化字段语法错误或输入模式混杂 |
| `E_MEMBER` | 列表成员不是合法的 Token 或 String（例如 Inner List 或 Integer） |
| `E_TYPE` | 已知参数类型不符合 RFC 9211（附层序号与参数名，不回显原始值） |

### 语义诊断（退出码 `1` 为阻断警告，`0` 为信息提示）

| 编号 | 级别 | 触发条件 |
|---|---|---|
| `W_HIT_FWD` | warning（阻断，退出码 1） | 同一层同时出现 `hit=true` 与 `fwd` |
| `W_NEEDS_FWD` | warning（阻断，退出码 1） | 未提供 `fwd` 却出现了 `fwd-status`、`stored` 或 `collapsed` |
| `I_UNKNOWN_FWD` | info（非阻断，退出码 0） | `fwd` 的 Token 值不在 RFC 9211 预定义的 8 类原因之中 |

## 4. 退出码优先级

当一次输入同时存在多类问题时，按严重级别取最大值：`2`（输入/解析错误） > `1`（语义阻断警告） > `0`（通过 / 仅信息提示）。
