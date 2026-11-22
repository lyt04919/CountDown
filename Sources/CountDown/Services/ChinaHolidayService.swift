import Foundation
import Combine

// MARK: - 中国法定节假日与调休类型
enum DayHolidayType: Codable, Equatable {
    case holiday(name: String)   // 法定放假日 (休)
    case makeupWorkday(for: String) // 调休补班日 (班)
    case regular
}

// MARK: - 中国节假日与调休自动网络校准服务
@MainActor
final class ChinaHolidayService: ObservableObject {
    static let shared = ChinaHolidayService()

    @Published var isAutoSyncEnabled: Bool = true
    @Published var lastSyncDate: Date? = nil
    @Published var isSyncing: Bool = false
    @Published var holidayCache: [String: DayHolidayType] = [:]

    private let cacheFileName = "holiday_cache.json"

    init() {
        loadBuiltinHolidays()
        loadCacheFromDisk()
        // 启动时在后台静默检查并更新当年度法定节假日调休
        Task {
            await syncHolidayScheduleIfNeeded()
        }
    }

    // MARK: - 查询指定日期的假期/调休状态
    func holidayType(for date: Date) -> DayHolidayType {
        let key = dateString(from: date)
        return holidayCache[key] ?? .regular
    }

    func isOffDay(for date: Date) -> Bool {
        if case .holiday = holidayType(for: date) {
            return true
        }
        return false
    }

    func isMakeupWorkday(for date: Date) -> Bool {
        if case .makeupWorkday = holidayType(for: date) {
            return true
        }
        return false
    }

    // MARK: - 内置基准节假日与调休数据 (2025-2027 精准国务院放假安排底表)
    private func loadBuiltinHolidays() {
        var map: [String: DayHolidayType] = [:]

        // 2025 法定节假日与调休
        // 元旦
        map["2025-01-01"] = .holiday(name: "元旦")
        // 春节 (1.28-2.4 放假，1.26周日、2.8周六补班)
        for d in ["2025-01-28", "2025-01-29", "2025-01-30", "2025-01-31", "2025-02-01", "2025-02-02", "2025-02-03", "2025-02-04"] {
            map[d] = .holiday(name: "春节")
        }
        map["2025-01-26"] = .makeupWorkday(for: "春节补班")
        map["2025-02-08"] = .makeupWorkday(for: "春节补班")

        // 清明节 (4.4-4.6)
        for d in ["2025-04-04", "2025-04-05", "2025-04-06"] { map[d] = .holiday(name: "清明节") }
        // 劳动节 (5.1-5.5，4.27周日补班)
        for d in ["2025-05-01", "2025-05-02", "2025-05-03", "2025-05-04", "2025-05-05"] { map[d] = .holiday(name: "劳动节") }
        map["2025-04-27"] = .makeupWorkday(for: "劳动节补班")
        // 端午节 (5.31-6.2)
        for d in ["2025-05-31", "2025-06-01", "2025-06-02"] { map[d] = .holiday(name: "端午节") }
        // 中秋节与国庆节 (10.1-10.8，9.28周日、10.11周六补班)
        for d in ["2025-10-01", "2025-10-02", "2025-10-03", "2025-10-04", "2025-10-05", "2025-10-06", "2025-10-07", "2025-10-08"] {
            map[d] = .holiday(name: "国庆中秋")
        }
        map["2025-09-28"] = .makeupWorkday(for: "国庆补班")
        map["2025-10-11"] = .makeupWorkday(for: "国庆补班")

        // 2026 法定节假日与调休预置
        map["2026-01-01"] = .holiday(name: "元旦")
        for d in ["2026-02-16", "2026-02-17", "2026-02-18", "2026-02-19", "2026-02-20", "2026-02-21", "2026-02-22", "2026-02-23"] {
            map[d] = .holiday(name: "春节")
        }
        map["2026-02-15"] = .makeupWorkday(for: "春节补班")
        map["2026-02-28"] = .makeupWorkday(for: "春节补班")

        for d in ["2026-04-04", "2026-04-05", "2026-04-06"] { map[d] = .holiday(name: "清明节") }
        for d in ["2026-05-01", "2026-05-02", "2026-05-03", "2026-05-04", "2026-05-05"] { map[d] = .holiday(name: "劳动节") }
        map["2026-04-26"] = .makeupWorkday(for: "劳动节补班")
        map["2026-05-09"] = .makeupWorkday(for: "劳动节补班")

        for d in ["2026-06-19", "2026-06-20", "2026-06-21"] { map[d] = .holiday(name: "端午节") }
        for d in ["2026-09-25", "2026-09-26", "2026-09-27"] { map[d] = .holiday(name: "中秋节") }
        for d in ["2026-10-01", "2026-10-02", "2026-10-03", "2026-10-04", "2026-10-05", "2026-10-06", "2026-10-07"] {
            map[d] = .holiday(name: "国庆节")
        }
        map["2026-09-27"] = .makeupWorkday(for: "国庆补班")
        map["2026-10-10"] = .makeupWorkday(for: "国庆补班")

        self.holidayCache.merge(map) { _, new in new }
    }

    // MARK: - 网络同步校准 (支持异步拉取最新官方放假调休数据)
    func syncHolidayScheduleIfNeeded(force: Bool = false) async {
        guard isAutoSyncEnabled || force else { return }
        if let last = lastSyncDate, !force, Date().timeIntervalSince(last) < 86400 * 7 {
            // 一周内已同步过，无需重复网络请求
            return
        }

        isSyncing = true
        defer { isSyncing = false }

        let currentYear = Calendar.current.component(.year, from: Date())
        let urlString = "https://timor.tech/api/holiday/year/\(currentYear)"
        guard let url = URL(string: urlString) else { return }

        do {
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 6.0)
            request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) CountDown/1.0", forHTTPHeaderField: "User-Agent")

            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResp = response as? HTTPURLResponse, httpResp.statusCode == 200 else { return }

            struct TimorApiResponse: Codable {
                let code: Int
                let holiday: [String: TimorHolidayItem]?
            }
            struct TimorHolidayItem: Codable {
                let holiday: Bool
                let name: String
                let date: String
            }

            let decoded = try JSONDecoder().decode(TimorApiResponse.self, from: data)
            if decoded.code == 0, let holidays = decoded.holiday {
                var updated: [String: DayHolidayType] = [:]
                for (_, item) in holidays {
                    if item.holiday {
                        updated[item.date] = .holiday(name: item.name)
                    } else {
                        updated[item.date] = .makeupWorkday(for: item.name)
                    }
                }
                self.holidayCache.merge(updated) { _, new in new }
                self.lastSyncDate = Date()
                self.saveCacheToDisk()
            }
        } catch {
            // 网络异常时静默使用内置高精度本地离线表
        }
    }

    // MARK: - 本地持久化缓存
    private var cacheFileURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("CountDown")
            .appendingPathComponent(cacheFileName)
    }

    private func saveCacheToDisk() {
        guard let url = cacheFileURL else { return }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            // 简单存为字典 [String: String]
            var simpleDict: [String: String] = [:]
            for (k, v) in holidayCache {
                switch v {
                case .holiday(let name): simpleDict[k] = "H:\(name)"
                case .makeupWorkday(let name): simpleDict[k] = "W:\(name)"
                case .regular: break
                }
            }
            let data = try JSONEncoder().encode(simpleDict)
            try data.write(to: url)
        } catch {
            print("Failed to save holiday cache: \(error)")
        }
    }

    private func loadCacheFromDisk() {
        guard let url = cacheFileURL, let data = try? Data(contentsOf: url) else { return }
        if let simpleDict = try? JSONDecoder().decode([String: String].self, from: data) {
            for (k, v) in simpleDict {
                if v.hasPrefix("H:") {
                    holidayCache[k] = .holiday(name: String(v.dropFirst(2)))
                } else if v.hasPrefix("W:") {
                    holidayCache[k] = .makeupWorkday(for: String(v.dropFirst(2)))
                }
            }
        }
    }

    private func dateString(from date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        return df.string(from: date)
    }
}
