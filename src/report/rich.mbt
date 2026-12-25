///|
fn html_escape(s : String) -> String {
  let buf = StringBuilder()
  for c in s {
    match c {
      '&' => buf.write_string("&amp;")
      '<' => buf.write_string("&lt;")
      '>' => buf.write_string("&gt;")
      '"' => buf.write_string("&quot;")
      '\'' => buf.write_string("&#39;")
      _ => buf.write_char(c)
    }
  }
  buf.to_string()
}

///|
fn action_zh(action : @model.HopAction) -> String {
  match action {
    Hit => "缓存命中"
    Forward => "已转发请求"
    Conflict => "语义冲突 (hit 与 fwd 共存)"
    Unknown => "行为未知"
  }
}

///|
fn reason_zh(r : @model.ForwardReason) -> String {
  match r {
    Bypass => "bypass (主动绕过缓存)"
    Method => "method (请求方法不可缓存)"
    UriMiss => "uri-miss (URI 未命中)"
    VaryMiss => "vary-miss (协商头未命中)"
    Miss => "miss (通用未命中)"
    Request => "request (请求指令要求转发)"
    Stale => "stale (缓存已过期，发起再验证)"
    Partial => "partial (仅持有部分响应)"
    UnknownToken(tok) => tok + " (厂商扩展原因)"
  }
}

///|
fn diag_zh(d : @model.Diagnostic) -> (String, String) {
  match d.code {
    W_HIT_FWD =>
      (
        "第 " +
        d.hop_index.to_string() +
        " 层同时出现 hit 与 fwd，存在语义冲突",
        "同一缓存层不应同时声称命中和转发，请检查代理或 CDN 的头生成逻辑。",
      )
    W_NEEDS_FWD => {
      let pname = match d.param_name {
        Some(p) => p
        None => "相关参数"
      }
      (
        "第 " +
        d.hop_index.to_string() +
        " 层在缺少 fwd 的情况下设置了 " +
        pname,
        "仅在请求实际转发（存在 fwd 参数）时才应输出 " +
        pname +
        "。",
      )
    }
    I_UNKNOWN_FWD =>
      (
        "第 " +
        d.hop_index.to_string() +
        " 层使用了非 RFC 9211 预定义的 fwd 原因",
        "请确认该 Token 是否为厂商自定义扩展，当前按非阻断提示处理。",
      )
    I_HIT_FALSE_WITH_FWD =>
      (
        "第 " +
        d.hop_index.to_string() +
        " 层在 fwd 存在时额外输出了 hit=?0",
        "依据 RFC 9211 第 2.1 节建议，存在 fwd 时省略 hit 参数更清晰。",
      )
  }
}

///|
/// Render a Chinese visual cache-chain trace for terminal display.
pub fn to_text_zh(report : @model.Report) -> String {
  let buf = StringBuilder()
  buf.write_string("Cache-Status 缓存链路诊断 (schema v")
  buf.write_string(report.schema_version.to_string())
  buf.write_string("，共 ")
  buf.write_string(report.hops.length().to_string())
  buf.write_string(" 层)\n")
  for i = 0; i < report.hops.length(); i = i + 1 {
    let h = report.hops[i]
    buf.write_string(
      "┌──────────────────────────────────────────┐\n",
    )
    buf.write_string("│ #")
    buf.write_string(h.index.to_string())
    buf.write_string(" ")
    if h.name_kind == String {
      buf.write_char('"')
      buf.write_string(h.name)
      buf.write_char('"')
    } else {
      buf.write_string(h.name)
    }
    buf.write_string("\n│ 状态：")
    buf.write_string(action_zh(h.action))
    match h.reason {
      Some(r) => {
        buf.write_string("\n│ 转发原因：")
        buf.write_string(reason_zh(r))
      }
      None => ()
    }
    match h.next_status {
      Some(st) => {
        buf.write_string("\n│ 下一跳状态码：")
        buf.write_string(st.to_string())
        buf.write_string(" (")
        buf.write_string(h.status_source.as_str())
        buf.write_string(")")
      }
      None =>
        if h.reason is Some(_) {
          buf.write_string("\n│ 下一跳状态码：未知")
        }
    }
    match h.ttl {
      Some(t) => {
        buf.write_string("\n│ 剩余新鲜时间 (TTL)：")
        buf.write_string(t.to_string())
        buf.write_string(" 秒")
      }
      None => ()
    }
    match h.stored {
      Some(b) => {
        buf.write_string("\n│ 是否存储响应：")
        buf.write_string(if b { "是" } else { "否" })
      }
      None => ()
    }
    match h.collapsed {
      Some(b) => {
        buf.write_string("\n│ 请求合并 (collapsed)：")
        buf.write_string(if b { "是" } else { "否 (尝试未合并)" })
      }
      None => ()
    }
    if h.has_key || h.has_detail || h.extensions.length() > 0 {
      buf.write_string("\n│ 脱敏字段：")
      if h.has_key {
        buf.write_string("key=<已隐藏> ")
      }
      if h.has_detail {
        buf.write_string("detail=<已隐藏> ")
      }
      if h.extensions.length() > 0 {
        buf.write_string("ext=[")
        for j = 0; j < h.extensions.length(); j = j + 1 {
          if j > 0 {
            buf.write_string(", ")
          }
          buf.write_string(h.extensions[j])
        }
        buf.write_string("]")
      }
    }
    buf.write_string(
      "\n└──────────────────────────────────────────┘\n",
    )
    if i + 1 < report.hops.length() {
      buf.write_string("                     ↓\n")
    }
  }
  if report.diagnostics.length() == 0 {
    buf.write_string("诊断结果：无语义冲突。\n")
  } else {
    buf.write_string("诊断发现：\n")
    for d in report.diagnostics {
      let (msg, sug) = diag_zh(d)
      buf.write_string("- [")
      buf.write_string(d.code.as_str())
      buf.write_string("] ")
      buf.write_string(msg)
      buf.write_string("\n  建议：")
      buf.write_string(sug)
      buf.write_char('\n')
    }
  }
  buf.to_string()
}

///|
/// Render a self-contained single-file HTML diagnostic report.
pub fn to_html(report : @model.Report) -> String {
  let buf = StringBuilder()
  buf.write_string(
    "<!doctype html><html lang=\"zh-CN\"><head><meta charset=\"utf-8\">",
  )
  buf.write_string("<title>MoonCacheTrace Report</title>")
  buf.write_string(
    "<style>body{font-family:system-ui,-apple-system,sans-serif;background:#0f172a;color:#e2e8f0;margin:0;padding:32px}.wrap{max-width:760px;margin:0 auto}h1{font-size:22px;margin:0 0 8px}.meta{color:#94a3b8;font-size:13px;margin-bottom:24px}.hop{background:#1e293b;border:1px solid #334155;border-radius:12px;padding:16px 20px}.hop-head{display:flex;justify-content:space-between;align-items:center;margin-bottom:10px}.name{font-weight:700;font-size:16px}.badge{padding:3px 10px;border-radius:999px;font-size:12px;font-weight:600}.b-hit{background:#064e3b;color:#6ee7b7}.b-forward{background:#78350f;color:#fcd34d}.b-conflict{background:#7f1d1d;color:#fca5a5}.b-unknown{background:#334155;color:#cbd5e1}.kv{display:grid;grid-template-columns:repeat(auto-fit,minmax(160px,1fr));gap:8px;font-size:13px;color:#cbd5e1}.arrow{text-align:center;color:#64748b;font-size:18px;margin:6px 0}.diag{margin-top:24px;background:#1e293b;border-left:4px solid #f59e0b;border-radius:8px;padding:14px 16px}.diag-w{border-left-color:#ef4444}.diag-title{font-weight:700;margin-bottom:4px}.diag-sug{color:#94a3b8;font-size:13px;margin-top:4px}</style></head><body><div class=\"wrap\">",
  )
  buf.write_string("<h1>MoonCacheTrace 缓存链路诊断报告</h1>")
  buf.write_string("<div class=\"meta\">Schema v")
  buf.write_string(report.schema_version.to_string())
  buf.write_string(" · Hops: ")
  buf.write_string(report.hops.length().to_string())
  buf.write_string(" · Exit Code: ")
  buf.write_string(report.exit_code.to_string())
  buf.write_string("</div>")
  for i = 0; i < report.hops.length(); i = i + 1 {
    let h = report.hops[i]
    let badge_cls = match h.action {
      Hit => "badge b-hit"
      Forward => "badge b-forward"
      Conflict => "badge b-conflict"
      Unknown => "badge b-unknown"
    }
    buf.write_string(
      "<div class=\"hop\"><div class=\"hop-head\"><span class=\"name\">#",
    )
    buf.write_string(h.index.to_string())
    buf.write_string(" ")
    buf.write_string(html_escape(h.name))
    buf.write_string("</span><span class=\"")
    buf.write_string(badge_cls)
    buf.write_string("\">")
    buf.write_string(html_escape(action_zh(h.action)))
    buf.write_string("</span></div><div class=\"kv\">")
    match h.reason {
      Some(r) => {
        buf.write_string("<div>转发原因: ")
        buf.write_string(html_escape(reason_zh(r)))
        buf.write_string("</div>")
      }
      None => ()
    }
    match h.ttl {
      Some(t) => {
        buf.write_string("<div>TTL: ")
        buf.write_string(t.to_string())
        buf.write_string("s</div>")
      }
      None => ()
    }
    match h.next_status {
      Some(st) => {
        buf.write_string("<div>下一跳状态: ")
        buf.write_string(st.to_string())
        buf.write_string(" (")
        buf.write_string(h.status_source.as_str())
        buf.write_string(")</div>")
      }
      None => ()
    }
    match h.stored {
      Some(b) => {
        buf.write_string("<div>Stored: ")
        buf.write_string(if b { "true" } else { "false" })
        buf.write_string("</div>")
      }
      None => ()
    }
    match h.collapsed {
      Some(b) => {
        buf.write_string("<div>Collapsed: ")
        buf.write_string(if b { "true" } else { "false" })
        buf.write_string("</div>")
      }
      None => ()
    }
    if h.has_key {
      buf.write_string("<div>key: &lt;redacted&gt;</div>")
    }
    if h.has_detail {
      buf.write_string("<div>detail: &lt;redacted&gt;</div>")
    }
    buf.write_string("</div></div>")
    if i + 1 < report.hops.length() {
      buf.write_string("<div class=\"arrow\">↓</div>")
    }
  }
  for d in report.diagnostics {
    let (msg, sug) = diag_zh(d)
    let cls = if d.severity == Warning { "diag diag-w" } else { "diag" }
    buf.write_string("<div class=\"")
    buf.write_string(cls)
    buf.write_string("\"><div class=\"diag-title\">[")
    buf.write_string(d.code.as_str())
    buf.write_string("] ")
    buf.write_string(html_escape(msg))
    buf.write_string("</div><div class=\"diag-sug\">建议：")
    buf.write_string(html_escape(sug))
    buf.write_string("</div></div>")
  }
  buf.write_string("</div></body></html>")
  buf.to_string()
}
