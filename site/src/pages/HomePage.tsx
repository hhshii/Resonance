import type { CSSProperties } from "react";
import {
  ActivityIcon,
  ArrowRightIcon,
  ClockIcon,
  HeadphonesIcon,
  LockIcon,
  ShieldCheckIcon,
  SmartphoneIcon,
} from "lucide-react";
import { Link } from "react-router-dom";
import type { Locale } from "@/components/Layout";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardDescription,
  CardFrame,
  CardFrameDescription,
  CardFrameHeader,
  CardFrameTitle,
  CardHeader,
  CardPanel,
  CardTitle,
} from "@/components/ui/card";

const WAVE_BARS = [
  { min: 0.24, max: 0.56, rest: 0.38, dur: 2.8, delay: 0.0 },
  { min: 0.30, max: 0.78, rest: 0.52, dur: 2.5, delay: 0.14 },
  { min: 0.26, max: 0.64, rest: 0.44, dur: 3.0, delay: 0.28 },
  { min: 0.38, max: 0.94, rest: 0.68, dur: 2.3, delay: 0.42 },
  { min: 0.34, max: 0.84, rest: 0.60, dur: 2.7, delay: 0.56 },
  { min: 0.44, max: 1.0, rest: 0.78, dur: 2.2, delay: 0.7 },
  { min: 0.32, max: 0.86, rest: 0.62, dur: 2.6, delay: 0.84 },
  { min: 0.28, max: 0.70, rest: 0.48, dur: 2.9, delay: 0.98 },
  { min: 0.40, max: 0.96, rest: 0.74, dur: 2.4, delay: 1.12 },
  { min: 0.46, max: 1.0, rest: 0.82, dur: 2.1, delay: 1.26 },
  { min: 0.34, max: 0.82, rest: 0.58, dur: 2.6, delay: 1.4 },
  { min: 0.26, max: 0.68, rest: 0.46, dur: 2.8, delay: 1.54 },
  { min: 0.38, max: 0.92, rest: 0.66, dur: 2.3, delay: 1.68 },
  { min: 0.42, max: 0.98, rest: 0.76, dur: 2.2, delay: 1.82 },
  { min: 0.30, max: 0.76, rest: 0.54, dur: 2.7, delay: 1.96 },
  { min: 0.24, max: 0.60, rest: 0.42, dur: 2.9, delay: 2.1 },
  { min: 0.36, max: 0.88, rest: 0.64, dur: 2.4, delay: 2.24 },
  { min: 0.32, max: 0.74, rest: 0.50, dur: 2.6, delay: 2.38 },
  { min: 0.22, max: 0.54, rest: 0.36, dur: 3.0, delay: 2.52 },
];

export function HomePage({ locale }: { locale: Locale }) {
  const isZh = locale === "zh";

  const highlights = isZh
    ? [
        {
          icon: ActivityIcon,
          tag: "总览与趋势",
          title: "多年历史，一眼读懂",
          desc: "直接读取 Apple 健康已有的耳机音频音量记录，无需导出压缩包，支持日 / 周 / 月 / 年趋势与全年足迹热力图。",
        },
        {
          icon: ClockIcon,
          tag: "24 小时节律",
          title: "昼夜表盘与时段分布",
          desc: "呈现你全天最常收听的黄金时段、工作日与周末差异，以及按声能加权计算的等效声级与 ≥80 dB 占比。",
        },
        {
          icon: HeadphonesIcon,
          tag: "耳机档案",
          title: "记录每副耳机的陪伴",
          desc: "自动按设备型号汇总时长占比、连续陪伴跨度与耳机之最榜单，支持两副耳机面对面数据对比。",
        },
        {
          icon: LockIcon,
          tag: "100% 离线",
          title: "零上传、无账号、无追踪",
          desc: "仅申请 HealthKit 只读权限，所有统计计算与缓存均留在你的设备本地，不连接任何第三方服务器。",
        },
      ]
    : [
        {
          icon: ActivityIcon,
          tag: "Overview & Trends",
          title: "Years of listening at a glance",
          desc: "Reads Apple Health's Headphone Audio Exposure samples directly with multi-scale trends, yearly heatmaps, and monthly calendars.",
        },
        {
          icon: ClockIcon,
          tag: "24-Hour Rhythm",
          title: "Circadian dial & weekday habits",
          desc: "Discover peak listening hours, compare weekday versus weekend habits, and inspect energy-weighted sound levels.",
        },
        {
          icon: HeadphonesIcon,
          tag: "Gear Directory",
          title: "Every pair of headphones, tracked",
          desc: "Groups listening duration, share breakdown, companionship span, awards, and head-to-head comparisons by headphone.",
        },
        {
          icon: LockIcon,
          tag: "100% Offline",
          title: "Zero uploads, accounts, or trackers",
          desc: "Read-only Apple Health access with zero analytics SDKs. Every calculation stays strictly inside your device.",
        },
      ];

  const pillars = isZh
    ? [
        { label: "数据来源", value: "Apple 健康 · 只读" },
        { label: "运行方式", value: "100% 本机离线" },
        { label: "适配设备", value: "iPhone · iPad · Duo" },
      ]
    : [
        { label: "Data Source", value: "Apple Health · Read-Only" },
        { label: "Architecture", value: "100% On-Device" },
        { label: "Platforms", value: "iPhone · iPad · Duo" },
      ];

  return (
    <div className="space-y-8 sm:space-y-12">
      {/* Intro Hero Banner (Pure Vector Acoustic Wave — Mobile-First, Zero Heavy Images) */}
      <CardFrame>
        <Card className="overflow-hidden">
          <CardPanel className="relative px-5 py-8 sm:px-10 sm:py-12">
            <div className="motion-stagger mx-auto flex max-w-2xl flex-col items-center text-center">
              <img
                src="/icon.png"
                alt="Resonance App Icon"
                className="mb-5 size-16 rounded-[16px] shadow-md ring-1 ring-black/5 sm:size-20 sm:rounded-[20px] dark:ring-white/10"
              />

              <Badge variant="info" size="lg" className="mb-4">
                <SmartphoneIcon className="size-3.5" />
                {isZh
                  ? "iPhone · iPad · iPhone Duo 原生应用"
                  : "Native for iPhone · iPad · iPhone Duo"}
              </Badge>

              <h1 className="font-heading text-2xl font-semibold tracking-tight sm:text-4xl">
                {isZh ? "听见习惯，看见回声" : "See the rhythm of your listening"}
              </h1>

              <p className="mt-3 max-w-xl text-sm leading-relaxed text-muted-foreground sm:text-base">
                {isZh
                  ? "耳机回声（Resonance）直接读取 Apple 健康已有的耳机音频记录，在设备本地呈现累计收听时长、24 小时节律、长期趋势与各副耳机陪伴档案。"
                  : "Resonance turns Apple Health's headphone audio records into calm, interactive views of your listening duration, 24-hour rhythm, trends, and headphones — strictly on-device."}
              </p>

              {/* Pure GPU-Composited Acoustic Waveform Intro Visual */}
              <div
                aria-hidden="true"
                className="mt-7 flex h-12 items-center justify-center gap-1.5 sm:h-14 sm:gap-2"
              >
                {WAVE_BARS.map((bar, idx) => (
                  <span
                    key={idx}
                    className="wave-bar block h-full w-1 rounded-full bg-info/80 sm:w-1.5"
                    style={
                      {
                        "--bar-min": bar.min,
                        "--bar-max": bar.max,
                        "--bar-rest": bar.rest,
                        "--bar-dur": `${bar.dur}s`,
                        "--bar-delay": `${bar.delay}s`,
                      } as CSSProperties
                    }
                  />
                ))}
              </div>

              <div className="mt-7 flex w-full flex-col items-stretch justify-center gap-2.5 sm:w-auto sm:flex-row sm:items-center">
                <Button
                  size="lg"
                  className="motion-press w-full sm:w-auto"
                  render={<Link to="/support" />}
                >
                  {isZh ? "使用帮助与反馈" : "Support & FAQ"}
                  <ArrowRightIcon className="size-4" />
                </Button>
                <Button
                  variant="outline"
                  size="lg"
                  className="motion-press w-full sm:w-auto"
                  render={<Link to="/privacy" />}
                >
                  <ShieldCheckIcon className="size-4" />
                  {isZh ? "查看隐私政策" : "Privacy Policy"}
                </Button>
              </div>
            </div>
          </CardPanel>
        </Card>

        <div className="grid grid-cols-1 divide-y sm:grid-cols-3 sm:divide-x sm:divide-y-0">
          {pillars.map((item) => (
            <div
              key={item.label}
              className="flex items-center justify-between px-5 py-3.5 sm:flex-col sm:items-center sm:justify-center sm:gap-0.5 sm:py-4"
            >
              <span className="text-xs text-muted-foreground">{item.label}</span>
              <span className="text-sm font-semibold text-foreground">
                {item.value}
              </span>
            </div>
          ))}
        </div>
      </CardFrame>

      {/* 4 Core Capability Cards */}
      <section
        className="motion-stagger grid grid-cols-1 gap-4 sm:grid-cols-2"
        aria-label={isZh ? "核心特性" : "Core Features"}
      >
        {highlights.map((item) => {
          const Icon = item.icon;
          return (
            <Card key={item.title} className="motion-card">
              <CardHeader>
                <div className="mb-1 flex items-center gap-2">
                  <span className="inline-flex size-8 items-center justify-center rounded-lg bg-muted text-foreground">
                    <Icon className="size-4" />
                  </span>
                  <Badge variant="secondary">{item.tag}</Badge>
                </div>
                <CardTitle className="text-base sm:text-lg">
                  {item.title}
                </CardTitle>
                <CardDescription className="text-sm leading-relaxed">
                  {item.desc}
                </CardDescription>
              </CardHeader>
            </Card>
          );
        })}
      </section>

      {/* Privacy Pledge Banner */}
      <CardFrame>
        <CardFrameHeader>
          <CardFrameTitle>
            {isZh ? "隐私优先的架构设计" : "Privacy-First by Architecture"}
          </CardFrameTitle>
          <CardFrameDescription>
            {isZh
              ? "纯原生 SwiftUI + Swift Charts + HealthKit，零第三方依赖"
              : "Pure native SwiftUI, Swift Charts & HealthKit — zero third-party SDKs"}
          </CardFrameDescription>
        </CardFrameHeader>
        <Card>
          <CardPanel className="flex flex-col items-start justify-between gap-4 py-5 sm:flex-row sm:items-center">
            <p className="text-sm leading-relaxed text-muted-foreground">
              {isZh
                ? "你的耳机音频记录仅在设备本地读取并计算，不会上传到任何服务器，也不会用于任何广告或数据分析。"
                : "Your headphone audio records are read and processed strictly on-device — never uploaded, sold, or shared with third parties."}
            </p>
            <Button
              variant="outline"
              className="motion-press shrink-0"
              render={<Link to="/privacy" />}
            >
              {isZh ? "阅读隐私政策" : "Privacy Policy"}
            </Button>
          </CardPanel>
        </Card>
      </CardFrame>
    </div>
  );
}
