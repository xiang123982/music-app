import Foundation
import JavaScriptCore

/// 内置 JS 运行环境（JavaScriptCore），用于加载 lx 风格的 .js 音源脚本
final class JSSourceEngine {
    static let shared = JSSourceEngine()

    private let ctx = JSContext()!
    private var handlerRegistered = false
    var scriptName: String?
    var loadError: String?

    private init() {
        ctx.exceptionHandler = { _, exc in
            print("JS error: \(exc?.toString() ?? "?")")
        }
        installBridge()
    }

    private func installBridge() {
        // 宿主 shim：提供 globalThis.lx（EVENT_NAMES / on / request / send / env / currentScriptInfo）
        let shim = """
        var __lastResult = null;
        var __handlers = {};
        globalThis.lx = {
          EVENT_NAMES: { request: 'request' },
          on: function (name, fn) { __handlers[name] = fn; },
          request: function (params, cb) {
            __lastResult = null;
            if (__handlers['request']) {
              __handlers['request'](params, function (res) {
                try { __lastResult = (typeof res === 'string') ? res : JSON.stringify(res); }
                catch (e) { __lastResult = String(res); }
                if (cb) cb(res);
              });
            }
          },
          send: function () {},
          env: { version: '1.0.0', platform: 'ios' },
          currentScriptInfo: { name: 'custom', version: '1.0.0', author: 'app' }
        };
        """
        ctx.evaluateScript(shim)

        // 同步 HTTP GET，供脚本内直接调用 __httpGet(url)
        let httpGet: @convention(block) (String) -> String = { url in
            guard let u = URL(string: url) else { return "" }
            var req = URLRequest(url: u, timeoutInterval: 12)
            req.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
            let sem = DispatchSemaphore(value: 0)
            var out = ""
            URLSession.shared.dataTask(with: req) { data, _, _ in
                if let d = data { out = String(data: d, encoding: .utf8) ?? "" }
                sem.signal()
            }.resume()
            sem.wait()
            return out
        }
        ctx.setObject(httpGet, forKeyedSubscript: "__httpGet" as NSString)
    }

    /// 加载脚本；返回错误信息（成功返回 nil）
    @discardableResult
    func load(script: String, name: String) -> String? {
        scriptName = name
        loadError = nil
        handlerRegistered = false
        ctx.evaluateScript(script)
        if let ex = ctx.exception {
            loadError = ex.toString() ?? "脚本执行失败"
            return loadError
        }
        handlerRegistered = true
        return nil
    }

    @discardableResult
    private func callAction(_ action: String, params: [String: Any]) -> JSValue? {
        guard handlerRegistered else { return nil }
        var p = params
        p["type"] = action
        ctx.evaluateScript("__lastResult = null;")
        ctx.objectForKeyedSubscript("lx")?.invokeMethod("request", withArguments: [p])
        return ctx.objectForKeyedSubscript("__lastResult")
    }

    /// 搜索（返回脚本产出的原始 JSON 字符串）
    func searchRaw(_ keyword: String) -> String? {
        callAction("search", params: ["keyword": keyword, "page": 1, "limit": 30])
        return ctx.objectForKeyedSubscript("__lastResult")?.toString()
    }

    /// 取流地址（musicId），返回脚本产出的原始结果
    func musicURL(musicId: String) -> String? {
        callAction("musicUrl", params: ["musicId": musicId, "quality": "128k"])
        return ctx.objectForKeyedSubscript("__lastResult")?.toString()
    }
}
