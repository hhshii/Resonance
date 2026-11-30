# AGENTS.md · Resonance / 耳机回声

## 产品方向

- 原生 iPhone App，最低 iOS 18（iOS 26+ 原生启用 Liquid Glass，iOS 18 优雅降级至系统材质），使用 SwiftUI、Swift Charts、HealthKit。直接读取 Apple 健康已有的「耳机音频音量」，不要求导出 ZIP。
- 优化优先级：数据正确、图表好读且可交互、界面简洁有辨识度。保留声波元素和原生 Liquid Glass 气质；优先将玻璃用于按钮、筛选等交互层，不必给每张数据卡片加玻璃。
- 色彩语义规范（四层分工，严格遵守）：
  - 主色（`Palette.accent`，跟随主题色）：一切单维度由低到高的连续强度色阶（年度热力图、7×24 时段矩阵、月历密度、小时柱图）严格同色系单调递进，绝不在最高档突兀跳色；
  - 对比辅色（`Palette.teal`）：双序列同图对比中的第二系列（工作日 vs 周末的周末、双耳机对比的第二副耳机）与 `<80 dB` 安全状态；
  - 暖色点缀（`Palette.amber`，严格控制在画面 <5% 占比）：仅用于带温度/活跃语义的微小锚点（今日太阳小图标、连续聆听火焰与 7 日圆点、趋势图叠在柱体上的 7 日均线、360° 表盘微指针珠），不染大段文字或整卡大面积底光；
  - 警示色（`Palette.volume`）：仅用于 `≥80 dB(A)` 高音量区间与提示。
- 保留可离线浏览的明确标注的演示模式。底栏保持总览、趋势、时段、音量、耳机五页。所有页面共用日期与设备筛选；默认全部历史，也支持 7 / 30 / 90 / 365 天和自选起止。长历史使用聚合图；每日图和热力日历按月浏览，不渲染多年逐日的所有标记。
- 中文界面文案要直接。检查小屏、动态字体、VoiceOver 标签与无数据状态；重要信息不只用颜色表达。

## 从哪里开始

| 路径 | 职责 |
| --- | --- |
| `Resonance/ResonanceApp.swift` | App 入口、原生标签、共享筛选及异步统计快照 |
| `Resonance/ListeningCharts.swift` | 各统计图表、细项选择、统计说明 |
| `Resonance/ListeningStore.swift` | HealthKit 只读授权、样本转换、设备分组和演示数据 |
| `Resonance/ListeningReport.swift` | 无 UI / HealthKit 依赖的统计逻辑 |
| `Tests/ListeningReportTests.swift` | 用合成样本运行的独立 Swift 回归测试 |
| `UITests/DashboardUITests.swift` | 模拟器演示模式的交互回归测试 |
| `Resonance/Resonance.entitlements` | HealthKit entitlement |
| `Resonance/Assets.xcassets`、`Scripts/make_icon.py` | 声波主屏图标和可复现生成器 |
| `Resonance/HardwareAssets`、`ResonanceWidgets/WidgetHardwareAssets` | 主 App（1024px）与小组件（260px）透明 HEIC 耳机硬件图 |
| `Resonance/HeadphoneCatalog.swift` | 离线耳机型号目录、品牌知识图谱、蓝牙 VID 与形态识别引擎 |
| `Scripts/ci_checks.py` | 多语言、工程卫生、HealthKit 只读与耳机图库/形态一致性静态检查 |
| `Resonance.xcodeproj` | iPhone 应用工程，共享 scheme 为 `Resonance` |

新增 Swift 文件时，确认已加入 Xcode target。本工程没有第三方依赖；没有明确需求时不要引入依赖、改签名设置或未经确认直接发布到 TestFlight。

## 耳机目录与硬件图资产规范

新增或调整任何耳机型号与硬件图片时，必须同时遵守以下三项约束（由 `Scripts/ci_checks.py` 自动强校验）：

1. **耳机规格与识别建模（`Resonance/HeadphoneCatalog.swift`）**：
   - 每个 `Spec` 的 `canonicalKey` 必须全局唯一；`matchAliases` 须覆盖中英文、空格/连写、数字与罗马数字变体，有硬件型号码（如 `A3048`、`T0022`、`M2437E1`）或蓝牙 PID 时一并填入。
   - 严格按真实佩戴形态设置 `visualKind` 与绑定素材：**入耳式（带硅胶耳塞套）**、**半入耳式（无硅胶套）**、**开放式（耳夹 / 耳挂 / 骨传导）**、**颈挂式**、**头戴式**必须各用其对应形态图，**严禁把半入耳型号绑定到带耳塞套的入耳图（或反之）**。
   - 严禁非 Apple / Beats 品牌复用 `HardwareAirPods*` 或 `HardwareEarPods`。未收录品牌或未收录形态只能落到对应的 3 套无标中性兜底图之一（`HardwareGenericOverEar` / `HardwareGenericInEar` / `HardwareGenericOpenEar`）。
   - 同步维护 `inferBrandAssetName` 与 `worldBrandRegistry`，确保未来新代或长尾型号能按品牌与形态正确归类；若新增了可识别素材映射，需同步递增 `CachedLaunchSnapshot.currentSchemaVersion`（`ListeningStore.swift`）以刷新启动缓存。
2. **耳机图片视觉要求**：
   - 仅保留耳机主体（TWS / 耳夹 / 耳挂为左右双耳 3/4 均衡视角；头戴式 / 骨传导 / 颈挂为单机 3/4 视角），**禁止包含充电盒、包装、文字、徽章（如 Hi-Res / RedDot 贴纸）、水印及底层投影**。
   - 必须为干净透明背景，在深色与浅色两种底色下双检无白边、无镂空误填洞、无裁切残边。
   - 每新增一套 `Hardware*.heic`，必须同步登记到 `Resonance/ListeningCharts.swift` 中 `HardwareProductView.isWhiteShell` 的浅壳/深壳列表，避免浅色模式白壳缺微光底托。
3. **图片格式、目录与体积约束**：
   - 统一采用带 Alpha 透明通道的 **HEIC（有损压缩质量 `q=0.85`）**，通过系统原生 `ImageIO`（`CGImageSourceCreateThumbnailAtIndex`）按目标像素硬件解码，零第三方依赖。
   - 主 App 素材放 `Resonance/HardwareAssets/<AssetName>.heic`（1024×1024，单图 ≤ 220 KB）；小组件素材放 `ResonanceWidgets/WidgetHardwareAssets/<AssetName>.heic`（260×260，单图 ≤ 45 KB）；**两端文件集合必须 100% 同步**。
   - **严禁**将 `Hardware*.imageset` PNG 放回 `Resonance/Assets.xcassets` 或 `ResonanceWidgets/WidgetAssets.xcassets`，防止 `Assets.car` 体积膨胀。

## 统计与隐私约束

- 保持 HealthKit 只读且最小授权：`.headphoneAudioExposure`。不要对查询重新加 90 天或其他固定下界；「全部历史」以最早有效样本为起点，不代表能恢复已删除的样本。不上传或记录真实样本、设备标识或导出包，不增加账户和云同步。测试只用合成数据。
- 样本是「有记录的音频播放」，不是佩戴时长。按所选日期范围裁剪，用本地日历切日、切小时；同一时间的重叠样本只计一次。保留跨午夜和夏令时用例。
- 两段记录间隔不超过 180 秒算同一次，间隔本身不计时长。若有累计播放至少 60 秒的会话，次数只数这些；否则保留短会话次数。
- 音量用按秒加权的等效声级：`10 × log10(Σ(t × 10^(dB/10)) / Σt)`，不要直接平均 dB。≥80 dB(A) 占比按实际时长算，不是医疗判断。
- 使用日均值只除以有记录的日期；近 7 日均线包含无记录日。所有日期范围、轴标签和日历网格以本地时区为准。
- 区分「全部耳机」与设备占比：前者跨设备去重；后者的分母是各设备各自去重后的时长之和。耳机标识缺失时用「未知耳机」，不要把记录它的手机或手表当耳机；同名同款可能合并，未做真机验证前不要承诺能区分每副耳机。
- 无样本不等于用户拒绝授权。HealthKit 不会直接告诉应用读取授权是否被拒绝；空态提示检查健康记录及授权，不下结论。

## 验证

从项目根目录运行，构建产物放 `.build/`：

```sh
mkdir -p .build/ModuleCache.noindex
swiftc -module-cache-path "$PWD/.build/ModuleCache.noindex" \
  Resonance/HeadphoneCatalog.swift Resonance/ListeningReport.swift \
  Resonance/Localization.swift Resonance/WidgetSnapshot.swift \
  Tests/ListeningReportTests.swift \
  -o .build/report-tests
.build/report-tests

python3 Scripts/ci_checks.py

xcodebuild -project Resonance.xcodeproj -scheme Resonance -configuration Debug \
  -destination 'generic/platform=iOS' -derivedDataPath "$PWD/.build/DerivedData" \
  CODE_SIGNING_ALLOWED=NO SDK_STAT_CACHE_ENABLE=NO COMPILER_INDEX_STORE_ENABLE=NO \
  ALWAYS_SEARCH_USER_PATHS=NO build
```

统计改动时添加边界用例，并重新构建。界面改动时用演示模式检查日期切换、按耳机筛选及点按图表。iPhone 18 Pro Max（iOS 27 模拟器）交互回归覆盖打开演示、切换全历史与自选日期、五个标签、筛选耳机、每日图表切换日期、热力图选择时段及音量区间。用 Xcode 的 Product → Test（⌘U）重跑；命令行用 `xcodebuild -project Resonance.xcodeproj -scheme Resonance -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO test`。真机授权及健康样本读取不属于自动化测试范围。不要把构建成功当成真机已验证。

## 真机安装与交付

- 每次完成代码修改并确认构建通过后，**优先尝试安装到 iPhone 真机**：先用 `xcrun devicectl list devices` 查找当前有线连接或同一局域网内已配对且可用的 iPhone，使用用户的开发团队签名、保持相同 bundle ID 直接构建并覆盖安装。
- 如果找不到可用的 iPhone 真机（例如设备未连接、锁屏/不在同一局域网或不可达），不要自行上传构建；先说明未检测到可用真机，并主动**询问用户是否需要打包上传到 TestFlight** 以通过 TestFlight 安装。
