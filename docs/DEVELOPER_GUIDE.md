# Kairos 开发手册

> 适用版本：Kairos 1.0 build 1  
> 最后更新：2026-12-26

## 1. 项目定位

Kairos（凯洛斯）是 macOS 原生的虚拟货币看盘与策略模拟工具，与 Philotes 同属希腊神话拟人概念命名系列。Kairos 的核心原则是：

1. 行情、策略和模拟结果放在同一条工作流里。
2. 只做公开行情、源码读取与纸面模拟，不接入真实交易下单。
3. 用户策略、头像、偏好和运行数据只保存在本机，不提交到 Git。
4. 内容层保持清晰、不透明；Liquid Glass 只用于侧栏、搜索、浮层和关键控件。
5. 日常改动只做 Debug 构建；只有明确要求发布时才生成 Release。

## 2. 环境与快速开始

### 2.1 环境

- macOS 14 或更新版本
- Xcode 27.3（当前开发环境）
- Swift 5 语言模式
- 公开网络访问：`api.binance.com`、`stream.binance.com`、`api.kraken.com`、`api.github.com`、GitHub 头像 CDN
- 研究脚本模式需要系统 Python 3，当前优先使用 `/usr/bin/python3`

### 2.2 打开和构建

```bash
cd outputs/Kairos

xcodebuild \
  -project Kairos.xcodeproj \
  -scheme Kairos \
  -configuration Debug \
  -derivedDataPath ../work/Kairos/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  build
```

在 Xcode 中打开 `Kairos.xcodeproj`，选择 `Kairos` scheme 和 `My Mac` 即可运行。

## 3. 代码结构

```text
Kairos/
├── Kairos.xcodeproj
├── Kairos/
│   ├── App/
│   │   ├── KairosApp.swift       # App/WindowGroup/Settings 场景
│   │   └── RootView.swift        # 一级路由、全局搜索、侧栏动画
│   ├── Models/
│   │   ├── MarketModels.swift    # 行情模型、样例与本地策略存储
│   │   ├── MarketDataStore.swift # Binance REST + WebSocket + K 线
│   │   ├── StrategySimulation.swift # 解析、回测、Python 运行器
│   │   └── AppPreferences.swift  # 语言、外观、账户与数据迁移
│   ├── Theme/
│   │   └── KairosTheme.swift     # 语义色、玻璃、面板、动效
│   ├── Views/
│   │   ├── OverviewView.swift
│   │   ├── MarketsView.swift
│   │   ├── StrategiesView.swift
│   │   ├── StrategySimulationPanel.swift
│   │   ├── SidebarView.swift
│   │   ├── SettingsView.swift
│   │   ├── AccountViews.swift
│   │   ├── MarketChartView.swift
│   │   └── CoreComponents.swift
│   ├── Assets.xcassets
│   └── Localizable.xcstrings
├── docs/DEVELOPER_GUIDE.md
├── examples/mean_reversion.py   # 项目自带的演示策略
├── dist/                         # 仅放明确要求生成的发布包和校验文件
└── README.md
```

## 4. 信息架构与界面

### 4.1 一级导航

侧栏有三个一级入口：

- 市场总览
- 实时行情
- 策略工坊

「市场总览」下有两个二级菜单：

- 策略对比：默认展示实时图表、策略对比结果或等待运行状态。
- 模拟设置：读取策略结构，设置初始资金、仓位、手续费与回测区间。

模拟成功后，若当前位于「市场总览」，界面自动回到「策略对比」。

### 4.2 侧栏

- 玻璃容器顶部从红绿灯下方开始，避免与窗口控制重叠。
- 支持展开宽度 224 pt 与收起宽度 64 pt。
- `sidebarCollapsed` 必须使用 `@State` 驱动动画，再写入 UserDefaults；不要直接用 `@AppStorage` 驱动可动画宽度。
- 展开时显示文字、快捷键、二三级导航；收起后只保留居中图标和在线状态点。
- 动画使用 `spring(response: 0.48, dampingFraction: 0.80, blendDuration: 0.14)`。
- 开启「减少动态效果」后不执行过渡。

### 4.3 Liquid Glass

- macOS 26+ 使用原生 `glassEffect` / `GlassEffectContainer`。
- 旧系统回退到系统 `ultraThinMaterial`。
- 开启「减少透明度」时回退为不透明系统背景。
- 内容卡片使用 `lumenPanel` 的语义色不透明表面，不把 Liquid Glass 铺在信息卡片上。

### 4.4 账户

- 右上角只保留搜索和头像；消息铃铛已移除。
- 鼠标悬停头像打开账户 popover，移入 popover 后保持打开，离开约 350 ms 后关闭。
- 用户名保存在 UserDefaults。
- 头像居中裁为 512×512 PNG，保存到应用支持目录。
- popover 可直接打开原生 Settings 窗口。

## 5. 行情系统

实现：`MarketDataStore.swift`

### 5.1 覆盖资产

当前公开行情覆盖：

| 代码 | Binance 交易对 |
| --- | --- |
| BTC | BTCUSDT |
| ETH | ETHUSDT |
| SOL | SOLUSDT |
| LINK | LINKUSDT |
| AVAX | AVAXUSDT |
| DOGE | DOGEUSDT |

### 5.2 实时更新

- WebSocket：每个交易对独立连接 `wss://stream.binance.com:443/ws/<symbol>@ticker`。
- REST 兜底：每 15 秒请求 `/api/v3/ticker/24hr`。
- 状态显示包括：正在连接、Binance 实时、Binance 轮询、正在重连、离线。
- WebSocket 与 REST 都失败时保留内存中的最后快照。

### 5.3 K 线

概览主图周期映射：

| 界面周期 | Binance interval | 数量 |
| --- | --- | --- |
| 1H | 1m | 60 |
| 24H | 15m | 96 |
| 1W | 1h | 168 |
| 1M | 4h | 180 |
| 1Y | 1d | 365 |

主图只使用接口返回数据；失败时显示错误占位，不生成伪造点。

## 6. 搜索

实现：`RootView.swift` 中的 `SearchPalette`

- `⌘K` 或顶部搜索入口打开命令面板。
- 搜索币种代码、英文名、中文别名、策略名称与 `.py` 文件名。
- 支持 BTC / Bitcoin / 比特币等匹配。
- 回车打开第一个结果，`Esc` 关闭。
- 选择资产回到市场总览并切换主图；选择策略打开市场总览并切换模拟对象。

## 7. 策略导入与本地存储

### 7.1 导入

- 支持 `NSOpenPanel` 多选与拖入 URL。
- 只接收 `.py`。
- 读取 UTF-8 文本，单文件最多保留前 28 KB 用于预览和模拟副本。
- 原始文件永远不会被应用修改。

### 7.2 持久化

- 存储位置：`~/Library/Application Support/Kairos/imported-strategies.json`
- 仅保存用户导入项，内置示例不写入。
- 1.0 版本首次启动会从旧 `LumenMarkets` 目录迁移一次。
- 重新启动后，导入顺序、文件名、源码与导入日期保持不变。

## 8. 策略读取

实现：`StrategyReader.analyze(_:)`

读取是静态文本分析，不执行代码。当前提取：

- 类名
- `symbol`
- `timeframe`
- 类级数值与字符串参数
- SMA / EMA / RSI / Z-Score / 布林带 / 唐奇安等指标信号
- 研究脚本中 `run("名称", ...)` 的名称
- 带中文标签且包含冒号和结果字段的 `print(...)` 策略名称
- 是否使用网络

「同期买入持有」只作为基准，不计入策略数量。

## 9. 本地模拟

实现：`StrategySimulationEngine`

### 9.1 回测设置

- 初始资金（USDT）
- 单次投入比例（5%–100%）
- 手续费率
- 回测区间

区间与 K 线：

| 区间 | 目标时长 |
| --- | --- |
| 1年 | 365 天 |
| 5个月 | 150 天 |
| 30天 | 30 天 |
| 15天 | 15 天 |
| 24小时 | 24 小时 |

内置引擎根据策略自身 `timeframe` 计算所需 K 线数，通过 Binance `endTime` 向前分页，最多请求 40,000 根。比如 1 年 + 1h 会获取 8,761 根。

### 9.2 当前可识别规则

1. **SMA + RSI 动量**
   - 读取 `history.sma(n)`、`history.rsi(n)` 与阈值。
   - 快线上穿慢线且 RSI 未过热时建仓。
   - 快线跌破慢线时平仓。
2. **区间上下轨**
   - 读取 `lower_band`、`upper_band`。
   - 价格低于下轨买入，高于上轨卖出。
3. **Z-Score 均值回归**
   - 读取 `entry_z_score`、`exit_z_score`、`window`。
   - Z-Score 低于入场阈值买入，高于退出阈值卖出。

结果包括：成交列表、期末权益、累计收益、最大回撤、胜率、已平仓数量和权益曲线。

### 9.3 增加新的内置规则

1. 在 `NativeStrategyRule` 增加 case。
2. 在 `StrategyReader.nativeRule(for:)` 增加识别条件。
3. 在 `StrategySimulationEngine.runNative` 增加信号计算。
4. 保持只读策略参数，不把未知输入当作可信代码。
5. 添加离线解析测试和真实 Binance K 线集成验证。

## 10. Python 研究脚本

实现：`PythonScriptRunner`

### 10.1 适用条件

适用于不是 Kairos 内置规则、但能独立运行并打印结果的研究脚本。当前解析器期望类似：

```text
策略名: 交易9笔 胜4负5 期末103985 收益+3.99% 空仓
同期买入持有 -18.76% 最新价 49353
```

策略行必须有名称、冒号和「收益 +x.xx%」；可选字段包括交易数、胜负、期末权益、持仓中/空仓/持仓 N 格。

### 10.2 运行机制

1. 用户明确点击运行。
2. 默认显示安全确认，可在设置中关闭。
3. 应用把临时副本写入系统临时目录。
4. 优先使用 `/usr/bin/python3 -I -B -u`。
5. 可用时通过 `/usr/bin/sandbox-exec` 加载：
   ```text
   (version 1)(allow default)(deny file-write*)
   ```
6. 环境变量只保留最小 PATH 与 Python 输出设置。
7. 标准输出与标准错误通过 Pipe 捕获。
8. 超时 45 秒，超时会终止进程。
9. 临时脚本在返回前删除。

限制：该配置禁止写文件，但没有禁止读取文件或网络访问，不是完整安全沙箱。不要把它宣传为「绝对安全执行」。

### 10.3 资金适配

临时副本会识别 `cash = <数值>`：

- 把首个账户基准值及同值数字替换为用户输入资金。
- 对包含网格逻辑且出现基准 10% 单格资金的脚本，同步按比例缩放单格资金。
- 仅修改临时副本，不写回导入文件。

### 10.4 区间适配

仅当源码包含 Kraken OHLC 与 `XXBTZUSD` 数据读取时：

| Kairos 区间 | Kraken interval | 截取根数 |
| --- | --- | --- |
| 1年 | 1440（日线） | 365 |
| 5个月 | 1440（日线） | 150 |
| 30天 | 60 | 720 |
| 15天 | 30 | 720 |
| 24小时 | 5 | 288 |

应用同时替换临时副本中的 `interval=` 与 `rows = ...` 切片。无法识别的脚本会按原逻辑运行，并在结果区提示区间未声明可调整。

### 10.5 其他 `.py` 的支持边界

可以运行：

- 独立研究脚本，能在 45 秒内结束；
- 只依赖当前 Python 环境已有的库；
- 输出能被上述协议解析。

只能读取、不能自动模拟：

- 依赖不存在第三方库；
- 需要 Python 3.10+ 但系统解释器过旧；
- 输出格式不同；
- 是自定义策略类，但不匹配内置规则；
- 超过执行时限。

## 11. 偏好、语言与外观

实现：`AppPreferences`

UserDefaults 键：

| Key | 说明 |
| --- | --- |
| `app.language` | `zh-Hans` / `en` |
| `app.appearance` | `system` / `light` / `dark` |
| `app.username` | 本地用户名 |
| `app.reduceMotion` | 减少动态效果 |
| `simulation.confirmPython` | Python 安全确认 |
| `simulation.initialCapital` | 默认模拟资金 |
| `simulation.allocationPercent` | 默认投入比例 |
| `simulation.feePercent` | 默认手续费 |
| `simulation.period` | 默认区间 |
| `ui.sidebarCollapsed` | 侧栏折叠状态 |

从旧 Bundle ID `com.shironotsu.lumenmarkets` 首次迁移时，会复制已知键，不复制任意未知数据。

### 11.1 本地化

- 源语言中文，英文资源在 `Localizable.xcstrings`。
- 界面静态 `Text` 使用 SwiftUI 本地化键。
- `AppSection.title`、`OverviewSubsection.title`、`AppAppearance.title`、`PaneTitle` 使用 `LocalizedStringKey`。
- 切换语言时根视图和 Settings 视图以语言作为 `id` 重建，确保本地化缓存立即刷新。
- 用户输入、策略源码、币种名称和交易对不翻译。

### 11.2 设置窗口

- 使用 SwiftUI `Settings` 场景，应用菜单 `Kairos → 设置…` 与 `⌘,` 打开。
- 「通用」：外观、减少动态效果、界面语言、默认模拟资金、Python 确认。
- 「开发者」：实时读取 `https://api.github.com/users/ShiroNotsuu`，显示 GitHub 头像、名称/登录名、简介和主页按钮。
- 网络失败显示重试，不缓存伪造开发者资料。

## 12. 隐私与 Git 规则

### 12.1 永不提交

- 用户导入的任何策略源码
- `imported-strategies.json`
- 账户头像、昵称备份、个人偏好
- API Key、Cookie、Token、私钥、签名证书
- 包含用户策略源码或运行结果的截图
- DerivedData、构建产物和个人 Xcode 状态

`.gitignore` 默认忽略所有 `*.py`，只显式放行项目自写示例 `examples/mean_reversion.py`。新增示例前必须确认不是用户策略。

### 12.2 提交前强制检查

```bash
git status --short
git ls-files | rg 'quant|private|strategy.*json|\.sqlite|avatar|\.env'
rg -n '交易|收益|import urllib|api\.kraken' --glob '*.py'
```

发现任何用户策略内容时，先停止提交并删除暂存区对象；若已推送，需要重写历史并通知用户轮换相关凭据。

## 13. 版本命名与发布

沿用 Philotes 规则：

- 营销版本：`MAJOR.MINOR`，如 `1.0`、`1.1`
- 构建号：全局单调递增整数，如 1、2、3、4
- Git tag：`v<版本>-build<构建号>`，例如 `v1.0-build1`
- 发布标题：`Kairos <版本> Build <构建号>`
- 分发包：`Kairos-<版本>-build<构建号>-macOS.zip`

当前首版：

- `MARKETING_VERSION = 1.0`
- `CURRENT_PROJECT_VERSION = 1`
- tag：`v1.0-build1`
- 包：`Kairos-1.0-build1-macOS.zip`

### 13.1 只在明确要求时发布

普通开发任务不自动升版本、不打包、不推 tag、不发布 Release。只有得到「更新发布包」「上传 Release」等明确指令后才执行完整流程。

### 13.2 发布步骤

1. Debug 构建与功能验证通过。
2. 检查 `.gitignore` 和待提交清单，确认无用户策略。
3. 更新 `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`。
4. Release 构建。
5. 复制 `Kairos.app`，验证 `codesign --verify --deep --strict`。
6. 生成 `Kairos-<version>-build<build>-macOS.zip`。
7. 在 `dist/SHA256SUMS.txt` 写入 SHA-256。
8. 冒烟启动 Release App。
9. 提交并推送 `main`。
10. 创建 annotated tag 并推送。
11. 创建 GitHub Release，上传 ZIP 与 `SHA256SUMS.txt`。

当前工程默认 ad-hoc 签名。没有 Developer ID 与公证时，Release 包应标注为本地签名构建；不能声称可无警告地面向任意 Mac 分发。

## 14. 测试清单

### 14.1 编译

- Debug：`CODE_SIGNING_ALLOWED=NO` 构建成功。
- Release：版本号、ICNS/Assets、Info.plist 正确。
- `plutil -lint` 检查工程与 Info.plist。

### 14.2 行情

- 启动后状态从连接中变为 Binance 实时。
- 六个资产价格持续更新。
- 断网时显示重连状态，不清空已加载内容。
- 切换币种与图表周期后请求对应 K 线。
- 悬停主图显示价格提示。

### 14.3 搜索

- `⌘K` 打开。
- 输入 BTC、Bitcoin、比特币均命中。
- 输入已导入策略名/文件名命中。
- 回车与鼠标选择都能跳转。

### 14.4 策略

- 导入 `.py` 后显示带行号高亮。
- 重启后仍在列表。
- 内置规则策略可得到交易数、期末权益、回撤、胜率与曲线。
- 研究脚本能拆分子策略，不把基准算为策略。
- 初始资金缩放与五档区间生效。
- 原文件不被修改。
- 关闭确认后不再弹窗；重新开启后恢复确认。

### 14.5 界面与系统

- 侧栏顶部不与红绿灯重叠。
- 侧栏展开/收起有连续弹簧动画，内容区随动，不瞬切。
- 重启记住折叠状态。
- 减少动态效果下不播放动画。
- 头像悬停可编辑用户名/头像。
- 顶栏无消息铃铛。
- Settings 中英文即时来回切换。
- 开发者页能从 GitHub 读取头像与登录名。

## 15. 已知限制与后续方向

- 行情仅覆盖六个 Binance Spot 交易对，尚无币种管理 UI。
- 公开行情没有账户、订单、持仓或真实交易能力。
- 研究脚本协议基于标准输出，不是通用 Python 策略 SDK。
- 外部脚本依赖系统 Python，应在设置中增加解释器选择与依赖检测。
- GitHub 开发者用户名当前固定为 `ShiroNotsuu`。
- 尚未完成 Developer ID 签名、公证和自动更新。
- 采用自定义 source-available 许可证 MITNC-1.1，不属于 OSI 开源许可证。

## 16. 维护约定

- 修改行情模型时同步检查概览、行情页、搜索与回测。
- 修改策略持久化时保留旧数据迁移。
- 新增可见文案时同步补 `Localizable.xcstrings`。
- 新增自定义玻璃前先检查是否属于功能层；内容卡片保持不透明。
- 提交前运行秘密与用户策略扫描。
- 不把本地 `work/`、`DerivedData/` 或用户目录内容纳入仓库。
