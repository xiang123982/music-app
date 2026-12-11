import Foundation
import JavaScriptCore

/// 内置 JS 运行环境（JavaScriptCore），兼容 lx 风格音源脚本的宿主接口：
/// globalThis.lx = { EVENT_NAMES, on, send, request(HTTP), env, version, utils, currentScriptInfo }
final class JSSourceEngine {
    static let shared = JSSourceEngine()

    private let ctx = JSContext()!
    private let queue = DispatchQueue(label: "js.source.engine")
    private(set) var scriptName: String?
    private(set) var loadError: String?
    /// inited 事件上报的 sources（JSON 字符串）
    private(set) var sourcesJSON: String?

    private init() {
        ctx.exceptionHandler = { _, exc in
            print("JS error: \(exc?.toString() ?? "?")")
        }
    }

    /// 从脚本头部注释解析 @name/@description/@version/@author
    private func parseInfo(_ script: String) -> [String: String] {
        var info: [String: String] = [:]
        let head = String(script.prefix(2000))
        for key in ["name", "description", "version", "author"] {
            if let r = head.range(of: "@\(key)\\s+([^\\n\\r*]+)", options: .regularExpression) {
                let line = String(head[r])
                let val = line.replacingOccurrences(of: "@\(key)", with: "", options: .regularExpression)
                    .trimmingCharacters(in: .whitespaces)
                info[key] = val
            }
        }
        return info
    }

    private func installBridge(info: [String: String]) {
        let infoJSON = (try? JSONSerialization.data(withJSONObject: info)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let shim = """
        var __handlers = {};
        var __lastResult = null;
        var __inited = null;
        globalThis.lx = {
          EVENT_NAMES: { request: 'request', inited: 'inited', 'musicUrl': 'musicUrl' },
          on: function (name, fn) { __handlers[name] = fn; },
          send: function (name, data) {
            if (name === 'inited') { try { __inited = JSON.stringify(data); } catch (e) {} }
          },
          request: function (url, opts, cb) { __nativeHttp(url, opts || {}, cb); },
          env: 'mobile',
          version: '2.0.0',
          utils: {},
          currentScriptInfo: JSON.parse('\(infoJSON.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'"))')
        };
        function __invokeAction(json) {
          __lastResult = null;
          var h = __handlers['request'];
          if (!h) { __lastResult = JSON.stringify({ ok: false, error: 'no handler' }); return; }
          try {
            var r = h(JSON.parse(json));
            if (r && typeof r.then === 'function') {
              r.then(function (v) {
                __lastResult = JSON.stringify({ ok: true, data: (v === undefined ? null : v) });
              }).catch(function (e) {
                __lastResult = JSON.stringify({ ok: false, error: String(e && e.message || e) });
              });
            } else {
              __lastResult = JSON.stringify({ ok: true, data: (r === undefined ? null : r) });
            }
          } catch (e) {
            __lastResult = JSON.stringify({ ok: false, error: String(e && e.message || e) });
          }
        }
        """
        ctx.evaluateScript(shim)

        // 同步 HTTP：cb(err, {statusCode, headers, body})，body 若为 JSON 自动转对象
        let http: @convention(block) (String, JSValue, JSValue) -> Void = { [weak self] url, opts, cb in
            guard let self = self, let u = URL(string: url) else {
                cb.call(withArguments: ["bad url"]); return
            }
            let method = opts.objectForKeyedSubscript("method")?.toString() ?? "GET"
            var req = URLRequest(url: u, timeoutInterval: 15)
            req.httpMethod = method
            req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
            if let headers = opts.objectForKeyedSubscript("headers")?.toDictionary() {
                for (k, v) in headers { req.setValue("\(v)", forHTTPHeaderField: "\(k)") }
            }
            if let bodyVal = opts.objectForKeyedSubscript("body"), !bodyVal.isUndefined, !bodyVal.isNull {
                if let s = bodyVal.toString() { req.httpBody = s.data(using: .utf8) }
            }
            let sem = DispatchSemaphore(value: 0)
            var respObj: [String: Any] = [:]
            var failed = false
            URLSession.shared.dataTask(with: req) { data, resp, err in
                if err != nil || data == nil { failed = true }
                else {
                    let http = resp as? HTTPURLResponse
                    var bodyAny: Any = String(data: data!, encoding: .utf8) ?? ""
                    if let obj = try? JSONSerialization.jsonObject(with: data!) { bodyAny = obj }
                    respObj = ["statusCode": http?.statusCode ?? 0,
                               "headers": http?.allHeaderFields ?? [:],
                               "body": bodyAny]
                }
                sem.signal()
            }.resume()
            sem.wait()
            if failed { cb.call(withArguments: ["network error"]) }
            else { cb.call(withArguments: [NSNull(), respObj]) }
            _ = self
        }
        ctx.setObject(http, forKeyedSubscript: "__nativeHttp" as NSString)
    }

    /// 加载脚本（阻塞至脚本顶层执行完成）；返回错误信息，成功返回 nil
    @discardableResult
    func load(script: String, name: String) -> String? {
        queue.sync {
            scriptName = name
            loadError = nil
            sourcesJSON = nil
            installBridge(info: parseInfo(script))
            ctx.exception = nil
            ctx.evaluateScript(script)
            // 排空微任务，让 inited 等异步上报落地
            ctx.evaluateScript("")
            if let ex = ctx.exception {
                loadError = ex.toString() ?? "脚本执行失败"
                return
            }
            sourcesJSON = ctx.objectForKeyedSubscript("__inited")?.toString()
        }
        return loadError
    }

    /// 调用脚本 request 事件（action: search / musicUrl / lyric / pic）
    private func invoke(action: String, source: String, info: [String: Any]) -> (ok: Bool, payload: String) {
        queue.sync {
            let params: [String: Any] = ["action": action, "source": source, "info": info]
            guard let data = try? JSONSerialization.data(withJSONObject: params),
                  let json = String(data: data, encoding: .utf8) else { return }
            let escaped = json.replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "'", with: "\\'")
            ctx.evaluateScript("__invokeAction('\(escaped)')")
            ctx.evaluateScript("") // 排空 Promise 微任务
        }
        let raw = ctx.objectForKeyedSubscript("__lastResult")?.toString() ?? ""
        guard let d = raw.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else {
            return (false, "无返回")
        }
        let ok = obj["ok"] as? Bool ?? false
        if ok {
            if let dataVal = obj["data"] {
                if let s = dataVal as? String { return (true, s) }
                if let dd = try? JSONSerialization.data(withJSONObject: dataVal),
                   let s = String(data: dd, encoding: .utf8) { return (true, s) }
            }
            return (true, "")
        }
        return (false, obj["error"] as? String ?? "失败")
    }

    /// 脚本声明的音源列表（key → 是否支持 search）
    var declaredSources: [(key: String, hasSearch: Bool)] {
        guard let s = sourcesJSON, let d = s.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let sources = obj["sources"] as? [String: Any] else { return [] }
        return sources.compactMap { key, val in
            let dict = val as? [String: Any]
            let actions = dict?["actions"] as? [String] ?? []
            return (key, actions.contains("search"))
        }
    }

    var hasSearch: Bool { declaredSources.contains { $0.hasSearch } }

    /// 搜索：返回脚本原始 JSON（list/total 等由脚本决定）
    func searchRaw(keyword: String, page: Int = 1, limit: Int = 30) -> String? {
        guard let src = declaredSources.first(where: { $0.hasSearch })?.key else { return nil }
        let r = invoke(action: "search", source: src,
                       info: ["keyword": keyword, "page": page, "limit": limit])
        return r.ok ? r.payload : nil
    }

    /// 取播放直链
    func musicURL(source: String, musicInfo: [String: Any], quality: String = "128k") -> String? {
        let r = invoke(action: "musicUrl", source: source,
                       info: ["musicInfo": musicInfo, "type": quality])
        return r.ok ? r.payload : nil
    }
}
