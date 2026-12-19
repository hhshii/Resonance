<p align="center">
  <img src="site/public/icon.png" width="112" height="112" alt="耳机回声应用图标">
</p>

<h1 align="center">耳机回声</h1>

<p align="center">适用于 iPhone 和 iPad 的耳机聆听统计。</p>

<p align="center">
  <a href="README.md" lang="en">English</a> · <strong>简体中文</strong>
</p>

<p align="center">
  <a href="https://apps.apple.com/app/id6839256369"><strong>在 App Store 下载</strong></a><br>
  支持 iOS 18 及 iPadOS 18 或更高版本
</p>

## 关于耳机回声

耳机回声读取 Apple「健康」中已有的耳机音量记录，帮你回顾自己听了多久、音量多大，以及用过哪些耳机。

## 主要功能

- **今日聆听**。查看当天的聆听时长、平均音量和每段聆听记录，对比今天和平时听了多久。
- **聆听历史**。按日、周、月、年查看趋势。通过 24 小时圆盘找出常听时段，或在热力日历中点开任意一天的记录。
- **耳机档案**。查看每副耳机的累计聆听时长、使用占比、各时段分布与硬件详情。
- **小组件与分享海报**。在主屏幕上查看聆听统计，或生成海报和朋友分享。

## 应用截图

<p align="center">
  <img src="AppStoreAssets/Screenshots/zh-Hans/02_today.png" width="30%" alt="今日聆听页面，展示累计时长和各时段分布">
  <img src="AppStoreAssets/Screenshots/zh-Hans/03_clock.png" width="30%" alt="24 小时昼夜圆盘，展示聆听高峰时段">
  <img src="AppStoreAssets/Screenshots/zh-Hans/05_gear.png" width="30%" alt="耳机档案，展示聆听时长和使用占比">
</p>

## 隐私

耳机回声仅申请读取 Apple「健康」中的耳机音量数据。统计在设备上计算，无需注册账号。

## 本地开发

在 Xcode 中打开 `Resonance.xcodeproj`，选择 `Resonance` 方案及 iPhone 或 iPad 模拟器。在仓库根目录运行项目检查。

```sh
./Scripts/verify.sh
```

使用 `./Scripts/verify.sh --fast` 可运行独立测试和静态检查。[开发文档](docs/agents/development.md) 也包含 `site/` 官网项目的验证方式。

## 支持与反馈

如有问题或建议，可以[通过邮件联系耳机回声](mailto:sngfw123@gmail.com)。
