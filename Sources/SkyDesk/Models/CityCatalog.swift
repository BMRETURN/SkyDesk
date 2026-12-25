import Foundation

public enum CityCatalog {
    public static let all: [City] = [
        // China major cities
        City(id: "beijing", nameCN: "北京", nameEN: "Beijing", region: "中国", latitude: 39.9042, longitude: 116.4074, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "shanghai", nameCN: "上海", nameEN: "Shanghai", region: "中国", latitude: 31.2304, longitude: 121.4737, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "shenzhen", nameCN: "深圳", nameEN: "Shenzhen", region: "中国", latitude: 22.5431, longitude: 114.0579, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "guangzhou", nameCN: "广州", nameEN: "Guangzhou", region: "中国", latitude: 23.1291, longitude: 113.2644, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "hangzhou", nameCN: "杭州", nameEN: "Hangzhou", region: "中国", latitude: 30.2741, longitude: 120.1551, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "chengdu", nameCN: "成都", nameEN: "Chengdu", region: "中国", latitude: 30.5728, longitude: 104.0668, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "chongqing", nameCN: "重庆", nameEN: "Chongqing", region: "中国", latitude: 29.5630, longitude: 106.5516, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "nanjing", nameCN: "南京", nameEN: "Nanjing", region: "中国", latitude: 32.0603, longitude: 118.7969, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "wuhan", nameCN: "武汉", nameEN: "Wuhan", region: "中国", latitude: 30.5928, longitude: 114.3055, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "xian", nameCN: "西安", nameEN: "Xi'an", region: "中国", latitude: 34.3416, longitude: 108.9398, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "suzhou", nameCN: "苏州", nameEN: "Suzhou", region: "中国", latitude: 31.2990, longitude: 120.5853, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "tianjin", nameCN: "天津", nameEN: "Tianjin", region: "中国", latitude: 39.3434, longitude: 117.3616, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "harbin", nameCN: "哈尔滨", nameEN: "Harbin", region: "中国", latitude: 45.8038, longitude: 126.5350, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "shenyang", nameCN: "沈阳", nameEN: "Shenyang", region: "中国", latitude: 41.8057, longitude: 123.4315, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "changchun", nameCN: "长春", nameEN: "Changchun", region: "中国", latitude: 43.8171, longitude: 125.3235, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "dalian", nameCN: "大连", nameEN: "Dalian", region: "中国", latitude: 38.9140, longitude: 121.6147, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "qingdao", nameCN: "青岛", nameEN: "Qingdao", region: "中国", latitude: 36.0671, longitude: 120.3826, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "jinan", nameCN: "济南", nameEN: "Jinan", region: "中国", latitude: 36.6512, longitude: 117.1201, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "zhengzhou", nameCN: "郑州", nameEN: "Zhengzhou", region: "中国", latitude: 34.7466, longitude: 113.6253, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "changsha", nameCN: "长沙", nameEN: "Changsha", region: "中国", latitude: 28.2282, longitude: 112.9388, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "xiamen", nameCN: "厦门", nameEN: "Xiamen", region: "中国", latitude: 24.4798, longitude: 118.0894, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "fuzhou", nameCN: "福州", nameEN: "Fuzhou", region: "中国", latitude: 26.0745, longitude: 119.2965, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "kunming", nameCN: "昆明", nameEN: "Kunming", region: "中国", latitude: 24.8801, longitude: 102.8329, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "sanya", nameCN: "三亚", nameEN: "Sanya", region: "中国", latitude: 18.2528, longitude: 109.5119, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "urumqi", nameCN: "乌鲁木齐", nameEN: "Urumqi", region: "中国", latitude: 43.8256, longitude: 87.6168, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "lhasa", nameCN: "拉萨", nameEN: "Lhasa", region: "中国", latitude: 29.6500, longitude: 91.1000, timeZoneIdentifier: "Asia/Shanghai"),
        City(id: "hongkong", nameCN: "香港", nameEN: "Hong Kong", region: "中国", latitude: 22.3193, longitude: 114.1694, timeZoneIdentifier: "Asia/Hong_Kong"),
        City(id: "macau", nameCN: "澳门", nameEN: "Macau", region: "中国", latitude: 22.1987, longitude: 113.5439, timeZoneIdentifier: "Asia/Macau"),
        City(id: "taipei", nameCN: "台北", nameEN: "Taipei", region: "中国", latitude: 25.0330, longitude: 121.5654, timeZoneIdentifier: "Asia/Taipei"),

        // Global favorites (great for dual-city / travel / snow hunting)
        City(id: "tokyo", nameCN: "东京", nameEN: "Tokyo", region: "日本", latitude: 35.6762, longitude: 139.6503, timeZoneIdentifier: "Asia/Tokyo"),
        City(id: "sapporo", nameCN: "札幌", nameEN: "Sapporo", region: "日本", latitude: 43.0618, longitude: 141.3545, timeZoneIdentifier: "Asia/Tokyo"),
        City(id: "kyoto", nameCN: "京都", nameEN: "Kyoto", region: "日本", latitude: 35.0116, longitude: 135.7681, timeZoneIdentifier: "Asia/Tokyo"),
        City(id: "seoul", nameCN: "首尔", nameEN: "Seoul", region: "韩国", latitude: 37.5665, longitude: 126.9780, timeZoneIdentifier: "Asia/Seoul"),
        City(id: "singapore", nameCN: "新加坡", nameEN: "Singapore", region: "新加坡", latitude: 1.3521, longitude: 103.8198, timeZoneIdentifier: "Asia/Singapore"),
        City(id: "bangkok", nameCN: "曼谷", nameEN: "Bangkok", region: "泰国", latitude: 13.7563, longitude: 100.5018, timeZoneIdentifier: "Asia/Bangkok"),
        City(id: "london", nameCN: "伦敦", nameEN: "London", region: "英国", latitude: 51.5072, longitude: -0.1276, timeZoneIdentifier: "Europe/London"),
        City(id: "paris", nameCN: "巴黎", nameEN: "Paris", region: "法国", latitude: 48.8566, longitude: 2.3522, timeZoneIdentifier: "Europe/Paris"),
        City(id: "zurich", nameCN: "苏黎世", nameEN: "Zurich", region: "瑞士", latitude: 47.3769, longitude: 8.5417, timeZoneIdentifier: "Europe/Zurich"),
        City(id: "reykjavik", nameCN: "雷克雅未克", nameEN: "Reykjavik", region: "冰岛", latitude: 64.1466, longitude: -21.9426, timeZoneIdentifier: "Atlantic/Reykjavik"),
        City(id: "newyork", nameCN: "纽约", nameEN: "New York", region: "美国", latitude: 40.7128, longitude: -74.0060, timeZoneIdentifier: "America/New_York"),
        City(id: "sanfrancisco", nameCN: "旧金山", nameEN: "San Francisco", region: "美国", latitude: 37.7749, longitude: -122.4194, timeZoneIdentifier: "America/Los_Angeles"),
        City(id: "seattle", nameCN: "西雅图", nameEN: "Seattle", region: "美国", latitude: 47.6062, longitude: -122.3321, timeZoneIdentifier: "America/Los_Angeles"),
        City(id: "vancouver", nameCN: "温哥华", nameEN: "Vancouver", region: "加拿大", latitude: 49.2827, longitude: -123.1207, timeZoneIdentifier: "America/Vancouver"),
        City(id: "sydney", nameCN: "悉尼", nameEN: "Sydney", region: "澳大利亚", latitude: -33.8688, longitude: 151.2093, timeZoneIdentifier: "Australia/Sydney"),
        City(id: "melbourne", nameCN: "墨尔本", nameEN: "Melbourne", region: "澳大利亚", latitude: -37.8136, longitude: 144.9631, timeZoneIdentifier: "Australia/Melbourne"),
        City(id: "dubai", nameCN: "迪拜", nameEN: "Dubai", region: "阿联酋", latitude: 25.2048, longitude: 55.2708, timeZoneIdentifier: "Asia/Dubai")
    ]

    public static func city(byId id: String) -> City {
        all.first(where: { $0.id == id }) ?? all[0]
    }

    public static func search(_ query: String) -> [City] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return all }
        return all.filter {
            $0.nameCN.lowercased().contains(trimmed)
                || $0.nameEN.lowercased().contains(trimmed)
                || $0.region.lowercased().contains(trimmed)
                || $0.id.contains(trimmed)
        }
    }
}
