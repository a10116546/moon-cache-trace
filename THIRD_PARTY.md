# 第三方依赖与参考清单

| 名称 | 版本 | 许可证 | 用途 |
|---|---|---|---|
| [Sam-Hui-dot/moon-sfv](https://github.com/Sam-Hui-dot/moon-sfv) | 0.1.0 | MIT | RFC 8941 / 9651 Structured Field Values 列表解析（仅由 `src/sfv_adapter` 封装调用） |
| [moonbitlang/x](https://github.com/moonbitlang/x) | 0.5.10 | Apache-2.0 | 跨平台文件系统读取（`moonbitlang/x/fs`，仅用于 CLI 与消费示例） |

## 浏览器分发

Playground 分发的 JS 含有 `Sam-Hui-dot/moon-sfv` 和 `moonbitlang/core` 的编译代码。随附的[第三方许可和声明](docs/playground/THIRD-PARTY-NOTICES.txt)收录了构建所用的 moon-sfv LICENSE、MoonBit Core LICENSE 和 NOTICE。更新依赖或工具链后，请同步核对这份文件。

## 规范参考

- [RFC 9211 — The Cache-Status HTTP Response Header Field](https://www.rfc-editor.org/rfc/rfc9211.html)
- [RFC 8941 / RFC 9651 — Structured Field Values for HTTP](https://www.rfc-editor.org/rfc/rfc9651.html)
