<p align="center">
  <img src="site/public/icon.png" width="112" height="112" alt="Resonance app icon">
</p>

<h1 align="center">Resonance</h1>

<p align="center">Headphone listening stats for iPhone and iPad.</p>

<p align="center">
  <strong>English</strong> · <a href="README.zh-CN.md" lang="zh-CN">简体中文</a>
</p>

<p align="center">
  <a href="https://apps.apple.com/app/id6839256369"><strong>Download on the App Store</strong></a><br>
  iOS 18+ and iPadOS 18+
</p>

## About

Resonance turns the headphone audio level history already in Apple Health into a record of your listening habits. See how long you listened, how loud it was, and which headphones you used.

## Features

- **Today.** See listening time, average volume, and each session on a timeline. Compare today's listening time with your usual pace.
- **Listening history.** Explore trends across days, weeks, months, and years. Use the 24-hour clock to find peak listening hours, or tap a date in the heatmap calendar to revisit a day.
- **Headphone profiles.** View each pair's listening time, share of total use, hourly patterns, and device milestones.
- **Widgets and posters.** Check your listening stats on the Home Screen or turn them into a poster to share.

## Screenshots

<p align="center">
  <img src="AppStoreAssets/Screenshots/en/02_today.png" width="30%" alt="Today view with listening duration and an hourly breakdown">
  <img src="AppStoreAssets/Screenshots/en/03_clock.png" width="30%" alt="24-hour clock showing peak listening hours">
  <img src="AppStoreAssets/Screenshots/en/05_gear.png" width="30%" alt="Headphone profile showing listening time and share of use">
</p>

## Privacy

Resonance requests read-only access to headphone audio levels in Apple Health. It computes your stats on your device and requires no account.

## Development

Open `Resonance.xcodeproj` in Xcode, choose the `Resonance` scheme, and select an iPhone or iPad simulator. Run the project checks from the repository root.

```sh
./Scripts/verify.sh
```

Use `./Scripts/verify.sh --fast` to run the standalone tests and static checks. The [development guide](docs/agents/development.md) also covers the website in `site/`.

## Support

For questions or feedback, [email Resonance support](mailto:sngfw123@gmail.com).
