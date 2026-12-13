import Foundation
import Security

struct Login: Codable { var server: String; var school: String; var user: String; var password: String }
struct UntisError: LocalizedError { var message: String; var errorDescription: String? { message } }
enum Vault {
    static let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "SchoolHub.WebUntis", kSecAttrAccount as String: "login"]
    static func load() -> Login? { var q = query; q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne; var result: CFTypeRef?; guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess, let d = result as? Data else { return nil }; return try? JSONDecoder().decode(Login.self, from: d) }
    static func save(_ login: Login) throws { let d = try JSONEncoder().encode(login); let status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: d] as CFDictionary); if status == errSecItemNotFound { var q = query; q[kSecValueData as String] = d; q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly; guard SecItemAdd(q as CFDictionary, nil) == errSecSuccess else { throw UntisError(message: "Keychain konnte nicht gespeichert werden.") } } else if status != errSecSuccess { throw UntisError(message: "Keychain-Fehler: \(status)") } }
    static func clear() { SecItemDelete(query as CFDictionary) }
}
actor Untis {
    let login: Login; let url: URL; let session: URLSession
    var sid: String?
    init(_ login: Login) throws {
        self.login = login
        let host = login.server.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard host.hasSuffix(".webuntis.com"), host.range(of: "^[a-z0-9-]+\\.webuntis\\.com$", options: .regularExpression) != nil else { throw UntisError(message: "Bitte nur den Servernamen eingeben, z. B. muster.webuntis.com.") }
        var c = URLComponents(); c.scheme = "https"; c.host = host; c.path = "/WebUntis/jsonrpc.do"; c.queryItems = [URLQueryItem(name: "school", value: login.school)]
        guard let u = c.url else { throw UntisError(message: "Ungültiger Server") }; url = u
        let config = URLSessionConfiguration.ephemeral; config.httpShouldSetCookies = false; config.timeoutIntervalForRequest = 25; session = URLSession(configuration: config)
    }
    func rpc(_ method: String, _ params: [String: Any] = [:]) async throws -> Any {
        var r = URLRequest(url: url); r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let sid { r.setValue("JSESSIONID=\(sid)", forHTTPHeaderField: "Cookie") }
        r.httpBody = try JSONSerialization.data(withJSONObject: ["id": UUID().uuidString,"jsonrpc":"2.0","method":method,"params":params])
        let (data,response) = try await session.data(for: r)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200, http.url?.host == url.host else { throw UntisError(message: "WebUntis-Verbindung fehlgeschlagen.") }
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw UntisError(message: "Ungültige Serverantwort") }
        if let error = obj["error"] as? [String: Any] { throw UntisError(message: error["message"] as? String ?? "WebUntis-Fehler") }
        guard let result = obj["result"] else { throw UntisError(message: "Keine Daten erhalten") }; return result
    }
    func fetch(from: Date, to: Date) async throws -> [Lesson] {
        guard let auth = try await rpc("authenticate", ["user":login.user,"password":login.password,"client":"SchoolHub"]) as? [String: Any], let token = auth["sessionId"] as? String, let id = auth["personId"] as? Int, let type = auth["personType"] as? Int, type == 5 else { throw UntisError(message: "Anmeldung als Schüler nicht möglich.") }; sid = token
        do {
            guard let raw = try await rpc("getTimetable", ["id":id,"type":type,"startDate":dayNumber(from),"endDate":dayNumber(to)]) as? [[String:Any]] else { throw UntisError(message: "Unerwartetes Stundenplanformat") }
            func names(_ method: String) async -> [Int:String] { let rows = (try? await rpc(method)) as? [[String:Any]] ?? []; var result: [Int:String] = [:]; for row in rows { if let id = row["id"] as? Int { result[id] = row["longName"] as? String ?? row["name"] as? String ?? "\(id)" } }; return result }
            let subjects = await names("getSubjects"); let rooms = await names("getRooms"); let teachers = await names("getTeachers")
            func resolve(_ row: [String:Any], _ key: String, _ lookup: [Int:String]) -> String { (row[key] as? [[String:Any]] ?? []).compactMap { item in item["longName"] as? String ?? item["name"] as? String ?? (item["id"] as? Int).map { lookup[$0] ?? "#\($0)" } }.joined(separator: ", ") }
            let lessons = raw.compactMap { row -> Lesson? in
                guard let id = row["id"] as? Int, let date = row["date"] as? Int, let start = row["startTime"] as? Int, let end = row["endTime"] as? Int else { return nil }
                let subject = resolve(row,"su",subjects)
                return Lesson(id:id,date:date,startTime:start,endTime:end,subject:subject.isEmpty ? "Unterricht" : subject,room:resolve(row,"ro",rooms),teacher:resolve(row,"te",teachers),code:row["code"] as? String ?? "")
            }.sorted { ($0.date,$0.startTime,$0.id) < ($1.date,$1.startTime,$1.id) }
            _ = try? await rpc("logout"); sid = nil; return lessons
        } catch { _ = try? await rpc("logout"); sid = nil; throw error }
    }
}
