import Foundation

/// 宽松 JSON：服务端返回结构随时会变，不写死 Codable，先保证能跑通。
typealias JSON = [String: Any]

extension Dictionary where Key == String, Value == Any {

    func str(_ key: String) -> String? {
        if let v = self[key] as? String { return v }
        if let v = self[key] as? NSNumber { return v.stringValue }
        return nil
    }

    func int(_ key: String) -> Int? {
        if let v = self[key] as? Int { return v }
        if let v = self[key] as? NSNumber { return v.intValue }
        if let v = self[key] as? String { return Int(v) }
        return nil
    }

    func bool(_ key: String) -> Bool? {
        if let v = self[key] as? Bool { return v }
        if let v = self[key] as? NSNumber { return v.boolValue }
        if let v = self[key] as? String { return ["1", "true", "yes"].contains(v.lowercased()) }
        return nil
    }

    func dict(_ key: String) -> JSON? { self[key] as? JSON }

    func array(_ key: String) -> [Any]? { self[key] as? [Any] }

    func listDicts(_ key: String) -> [JSON] {
        (self[key] as? [Any])?.compactMap { $0 as? JSON } ?? []
    }

    /// 按 key 路径取值：path("data", "list")
    func path(_ keys: String...) -> Any? {
        var cur: Any? = self
        for k in keys {
            guard let d = cur as? JSON else { return nil }
            cur = d[k]
        }
        return cur
    }

    /// 在返回体里递归找第一个出现的数组（服务端字段名不固定时兜底）
    func firstArray() -> [JSON] {
        for (_, v) in self {
            if let arr = v as? [Any] {
                let dicts = arr.compactMap { $0 as? JSON }
                if !dicts.isEmpty { return dicts }
            }
            if let d = v as? JSON, !d.isEmpty {
                let found = d.firstArray()
                if !found.isEmpty { return found }
            }
        }
        return []
    }
}
