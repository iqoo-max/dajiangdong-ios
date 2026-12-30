import Foundation
import WebKit

/// 把 App 内置的 `www/` 目录通过 `app://localhost/...` 提供给 WKWebView。
/// 使用自定义 scheme（而非 file://）可让 localStorage、history、fetch 等行为与正常网站一致，
/// 离线也能打开页面，且数据能稳定持久化在 App 沙盒里。
final class AppSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "app"
    static let host = "localhost"

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else {
            urlSchemeTask.didFailWithError(URLError(.badURL))
            return
        }

        let name: String
        if url.path.isEmpty || url.path == "/" {
            name = "index.html"
        } else {
            name = (url.path as NSString).lastPathComponent
        }
        let ext = (name as NSString).pathExtension
        let base = (name as NSString).deletingPathExtension

        var fileURL = Bundle.main.url(
            forResource: base,
            withExtension: ext.isEmpty ? nil : ext,
            subdirectory: "www"
        )
        // 找不到对应文件时回落到首页（单页应用，路由走 hash）
        if fileURL == nil {
            fileURL = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "www")
        }
        guard let file = fileURL, let data = try? Data(contentsOf: file) else {
            urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
            return
        }

        let headers: [String: String] = [
            "Content-Type": Self.mimeType(for: file.pathExtension),
            "Content-Length": String(data.count),
            "Access-Control-Allow-Origin": "*",
            "Cache-Control": "no-store"
        ]
        guard let response = HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: "HTTP/1.1",
            headerFields: headers
        ) else {
            urlSchemeTask.didFailWithError(URLError(.cannotParseResponse))
            return
        }
        urlSchemeTask.didReceive(response)
        urlSchemeTask.didReceive(data)
        urlSchemeTask.didFinish()
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
        // 单次请求瞬间完成，无需中断处理
    }

    private static func mimeType(for ext: String) -> String {
        switch ext.lowercased() {
        case "html", "htm": return "text/html; charset=utf-8"
        case "js", "mjs": return "text/javascript; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "json": return "application/json; charset=utf-8"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "gif": return "image/gif"
        case "svg": return "image/svg+xml"
        case "webp": return "image/webp"
        case "ico": return "image/x-icon"
        case "woff2": return "font/woff2"
        default: return "application/octet-stream"
        }
    }
}
