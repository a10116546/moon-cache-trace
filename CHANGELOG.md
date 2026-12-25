# Changelog

## v0.1.0 (2026-12-25)

- 完成核心数据模型（`src/model`）、64 KiB 有界输入拆分（`src/input`）与 `Sam-Hui-dot/moon-sfv` 适配层（`src/sfv_adapter`）。
- 实现 RFC 9211 第 2 节全部 8 类转发原因、参数类型校验、冲突诊断（`W_HIT_FWD`、`W_NEEDS_FWD`、`I_UNKNOWN_FWD`）与 128 层上限保护。
- 实现 JSON v1 报告、终端表格渲染、敏感值脱敏（`key`、`detail`、扩展参数）及 `inspect` CLI（退出码 0/1/2，stdout/stderr 严格分离）。
- 完成 C01–C32 验收测试矩阵、RFC 9211 第 3 节规范样例测试及独立下游消费示例（`src/examples/consumer`）字节级一致验证。
