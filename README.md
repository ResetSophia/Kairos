# Kairos

**Kairos（凯洛斯）** 是一个 macOS 原生虚拟货币看盘与策略模拟应用。名字与 Philotes 同属希腊神话拟人概念系列，意为“恰逢其时的关键时刻”。

Kairos 使用 SwiftUI、AppKit 与 macOS 原生 Liquid Glass 构建，界面克制、偏工具属性：把实时行情、自选列表、策略读取、模拟资产设置、回测结果和策略对比放在同一个工作流里。

## 当前能力

- **实时行情**：Binance Spot 公共 REST 轮询作为兜底，六路 WebSocket 实时更新 BTC、ETH、SOL、LINK、AVAX、DOGE。
- **真实 K 线**：主图按 1H / 24H / 1W / 1M / 1Y 请求 Binance K 线，支持悬停十字线与价格提示。
- **全局搜索**：`⌘K` 打开命令面板，可按交易代码、英文名、中文别名或策略文件名搜索。
- **策略导入**：选择或拖入 `.py`，读取 UTF-8 源码并保存到本机；默认最大预览 28 KB，重启后仍可继续查看。
- **策略读取**：识别类名、交易对、周期、指标、数值参数，以及研究脚本中声明的多个子策略。
- **本地模拟**：支持初始资金、单次仓位、手续费与 `1年 / 5个月 / 30天 / 15天 / 24小时` 区间。
- **内置规则回测**：对可识别的 SMA + RSI、区间上下轨、Z-Score 均值回归策略，用 Binance K 线在 Swift 内完成纸面回测。
- **研究脚本运行**：对独立 Python 研究脚本，使用本机 Python 3 在临时副本和受限环境中运行，读取标准输出并拆分为策略对比卡。
- **账户与设置**：头像悬停显示本地账户，可修改用户名和头像；原生 `Settings` 窗口包含外观、语言、减少动态效果、默认资金、Python 安全确认与 GitHub 开发者资料。
- **中英界面**：简体中文与 English 可即时切换。
- **可折叠侧边栏**：macOS 风格弹簧动画，折叠为图标栏，并记住上次状态。

## 安全边界

- Kairos 当前只做**看盘、读取和纸面模拟**，不会向交易所提交订单，也不保存交易所 API Key。
- 行情来自公开接口，不保证交易执行级精度。
- 研究脚本模式会真实执行本地 Python 代码。虽然运行副本禁止写文件并设置 45 秒超时，但脚本仍能读取文件和访问网络，因此只应运行可信来源的 `.py`。
- 用户导入的策略、账户头像、运行记录、个人偏好、密钥和截图永远不进入 Git 仓库。

## 运行

需要 macOS 14 或更新版本，以及 Xcode 27.3 或兼容版本。

1. 打开 `Kairos.xcodeproj`。
2. 选择 `Kairos` scheme 和 `My Mac`。
3. 点击 Run。

命令行构建：

```bash
xcodebuild \
  -project Kairos.xcodeproj \
  -scheme Kairos \
  -configuration Debug \
  -derivedDataPath ../DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  build
```

## 版本

当前版本遵循 Philotes 的版本命名方式：

- Xcode：`MARKETING_VERSION = 1.0`，`CURRENT_PROJECT_VERSION = 1`
- Git tag：`v1.0-build1`
- macOS 分发包：`Kairos-1.0-build1-macOS.zip`

## 文档

完整的架构、策略运行机制、数据存储、隐私规则、测试清单与发布流程见 [开发手册](docs/DEVELOPER_GUIDE.md)。

## 开发者

- GitHub：[ShiroNotsuu](https://github.com/ShiroNotsuu)

## 许可

ResetSophia 拥有的原创内容采用 **[MIT + No Capture License 1.1（MITNC-1.1）](LICENSE)**。

这是带行为排除条款的 **source-available** 许可证，不是 OSI 认证的开源许可证：绝大多数个人、研究者和企业继续获得类似 MIT 的广泛权利；以公开知识训练模型、却对公众研究施加不对称限制或只向少数特权方开放前沿能力的机构不在授权范围内。

采用该许可证的原因与完整立场见：[反对知识圈地：我们为什么采用 MITNC-1.1](docs/KNOWLEDGE-NO-CAPTURE.md)。
