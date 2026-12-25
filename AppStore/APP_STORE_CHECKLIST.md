# Mac App Store 上架清单（定价 ¥0 免费）

本仓库已提前备好 Mac App Store 所需的沙盒权限、隐私清单与 `Info.plist` 合规字段，只需在安装完整版 **Xcode** 后按以下 4 步即可提交审核：

## 1. 在 Xcode 中打开工程
```bash
open Package.swift
```
或新建一个 macOS App Target（Bundle ID 建议改为你自己的开发者前缀，例如 `com.yourname.skydesk`），将 `Sources/SkyDesk` 全部源文件及 `AppStore/SkyDesk.entitlements`、`AppStore/PrivacyInfo.xcprivacy` 拖入 Target。

## 2. 确认签名与沙盒配置（已预配置）
- **App Sandbox**：`YES`（已在 `AppStore/SkyDesk.entitlements` 启用）
- **Outgoing Connections (Client)**：`YES`（用于直连 Open-Meteo 天气与全球城市搜索）
- **Location**：`YES`（仅在用户主动点击「定位当前城市」时触发）
- **App Category**：`Weather`（`public.app-category.weather`）
- **Privacy Manifest**：已附带 `AppStore/PrivacyInfo.xcprivacy`（声明 `NSPrivacyAccessedAPICategoryUserDefaults` 理由 `CA92.1`，无广告追踪）
- **加密合规**：`ITSAppUsesNonExemptEncryption = false`

## 3. 免费定价与天气源说明
- 在 App Store Connect 中将价格设为 **¥0 / Free**。
- 当前默认使用的 **Open-Meteo** 公开接口对非商业/免费应用免费开放（无需 API Key）；如未来打算转为付费软件或增加商用保障，可启用 Apple Developer 账号自带的 **WeatherKit**（每月 50 万次免费额度）替换 `WeatherProvider`。

## 4. 审核备注建议（App Review Notes）
> SkyDesk is a lightweight menubar desktop weather overlay app. It only reads public window bounds (`CGWindowBounds`) via `CGWindowListCopyWindowInfo` to let snow and raindrops interact with window top edges—it never reads third-party window titles or screen pixels, and requires no Screen Recording or Accessibility permissions.
