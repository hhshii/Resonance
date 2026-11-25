import {
  ActivityIcon,
  ArrowRightIcon,
  ClockIcon,
  HeadphonesIcon,
  LockIcon,
  ShieldCheckIcon,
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
import { Tabs, TabsList, TabsPanel, TabsTab } from "@/components/ui/tabs";

export function HomePage({ locale }: { locale: Locale }) {
  const isZh = locale === "zh";

  const features = isZh
    ? [
        {
          icon: ActivityIcon,
          tag: "总览与趋势",
          title: "多年收听历史，一眼读懂",
          desc: "直接读取 Apple 健康已有的耳机音频音量记录，支持日 / 周 / 月 / 年多尺度趋势、全年热力图与按月足迹回溯。",
        },
        {
          icon: ClockIcon,
          tag: "昼夜节律",
          title: "360° 24 小时表盘与时段矩阵",
          desc: "直观发现你最常戴耳机的黄金时段，对比工作日与周末收听习惯，掌握等效声级与 80 dB 占比。",
        },
        {
          icon: HeadphonesIcon,
          tag: "耳机档案",
          title: "每一副耳机的专属陪伴记录",
          desc: "自动按型号与代际归类统计时长、占比排行、耳机之最榜单，并支持两副耳机面对面数据对比。",
        },
        {
          icon: LockIcon,
          tag: "绝对本地",
          title: "零上传、无账号、无追踪",
          desc: "仅申请 HealthKit 耳机音频只读权限，所有去重、切片与图表运算都在你的 iPhone / iPad 本机离线完成。",
        },
      ]
    : [
        {
          icon: ActivityIcon,
          tag: "Overview & Trends",
          title: "Years of listening history at a glance",
          desc: "Reads Apple Health's existing Headphone Audio Exposure samples directly with multi-scale trends, annual heatmaps, and monthly calendars.",
        },
        {
          icon: ClockIcon,
          tag: "Circadian Rhythm",
          title: "360° 24-hour dial & weekday matrix",
          desc: "Spot your peak listening hours, compare weekday versus weekend habits, and check energy-weighted equivalent sound levels.",
        },
        {
          icon: HeadphonesIcon,
          tag: "Gear Directory",
          title: "Every pair of headphones, tracked",
          desc: "Breaks down listening share, companionship span, superlative awards, and head-to-head comparisons across your headphones.",
        },
        {
          icon: LockIcon,
          tag: "Strictly On-Device",
          title: "Zero uploads, accounts, or trackers",
          desc: "Read-only HealthKit access with zero third-party SDKs. Every calculation stays strictly inside your iPhone or iPad.",
        },
      ];

  const previews = [
    {
      id: "ipad-overview",
      label: isZh ? "iPad 总览" : "iPad Overview",
      src: "/shots/ipad-overview.jpg",
      alt: isZh ? "耳机回声 iPad 双栏总览" : "Resonance iPad overview",
      portrait: false,
    },
    {
      id: "ipad-clock",
      label: isZh ? "昼夜表盘" : "24h Dial",
      src: "/shots/ipad-clock.jpg",
      alt: isZh ? "耳机回声 24 小时昼夜表盘" : "Resonance 24-hour chronometer",
      portrait: false,
    },
    {
      id: "ipad-gear",
      label: isZh ? "耳机档案" : "Gear",
      src: "/shots/ipad-gear.jpg",
      alt: isZh ? "耳机回声各耳机时长占比与耳机之最" : "Resonance headphone directory",
      portrait: false,
    },
    {
      id: "iphone-overview",
      label: isZh ? "iPhone 竖屏" : "iPhone",
      src: "/shots/iphone-overview.jpg",
      alt: isZh ? "耳机回声 iPhone 竖屏总览" : "Resonance iPhone portrait",
      portrait: true,
    },
  ];

  return (
    <div className="space-y-14">
      <section className="mx-auto max-w-2xl text-center space-y-5">
        <div className="flex justify-center">
          <img
            src="/icon.png"
            alt="Resonance App Icon"
            className="size-20 rounded-[20px] shadow-md ring-1 ring-black/5 dark:ring-white/10"
          />
        </div>

        <div className="flex justify-center">
          <Badge variant="info" size="lg">
            {isZh ? "原生支持 iPhone · iPad · iPhone Duo" : "Native for iPhone · iPad · iPhone Duo"}
          </Badge>
        </div>

        <h1 className="font-heading text-3xl font-semibold tracking-tight sm:text-5xl">
          {isZh ? "听见习惯，看见回声" : "See the rhythm of your listening"}
        </h1>

        <p className="text-base text-muted-foreground leading-relaxed sm:text-lg">
          {isZh
            ? "耳机回声（Resonance）直接读取 Apple 健康已有的耳机音频记录，在设备本地呈现你的累计聆听时长、24 小时节律、长期趋势与各副耳机陪伴档案。"
            : "Resonance turns Apple Health's headphone audio records into calm, interactive charts of your listening duration, 24-hour rhythm, trends, and headphones — 100% locally."}
        </p>

        <div className="flex flex-wrap items-center justify-center gap-3 pt-1">
          <Button size="lg" render={<Link to="/support" />}>
            {isZh ? "使用指南与反馈" : "Support & FAQ"}
            <ArrowRightIcon className="size-4" />
          </Button>
          <Button variant="outline" size="lg" render={<Link to="/privacy" />}>
            <ShieldCheckIcon className="size-4" />
            {isZh ? "查看隐私政策" : "Privacy Policy"}
          </Button>
        </div>
      </section>

      <section aria-label={isZh ? "应用界面预览" : "App previews"}>
        <CardFrame>
          <CardFrameHeader className="sm:flex-row sm:items-center sm:justify-between">
            <div>
              <CardFrameTitle>
                {isZh ? "实机界面预览" : "Interface Preview"}
              </CardFrameTitle>
              <CardFrameDescription>
                {isZh
                  ? "原生 SwiftUI、Swift Charts 与 Liquid Glass，支持深浅色与大屏双栏自适应"
                  : "Native SwiftUI, Swift Charts, and adaptive two-column layouts"}
              </CardFrameDescription>
            </div>
          </CardFrameHeader>
          <Card>
            <CardPanel className="pt-5">
              <Tabs defaultValue="ipad-overview" className="items-center gap-5">
                <TabsList>
                  {previews.map((item) => (
                    <TabsTab key={item.id} value={item.id}>
                      {item.label}
                    </TabsTab>
                  ))}
                </TabsList>
                {previews.map((item) => (
                  <TabsPanel
                    key={item.id}
                    value={item.id}
                    className="flex w-full justify-center"
                  >
                    <div
                      className={
                        item.portrait
                          ? "overflow-hidden rounded-2xl border bg-muted/40 shadow-sm max-w-[320px]"
                          : "overflow-hidden rounded-2xl border bg-muted/40 shadow-sm w-full"
                      }
                    >
                      <img
                        src={item.src}
                        alt={item.alt}
                        className="block h-auto w-full"
                        loading="lazy"
                      />
                    </div>
                  </TabsPanel>
                ))}
              </Tabs>
            </CardPanel>
          </Card>
        </CardFrame>
      </section>

      <section className="grid gap-4 sm:grid-cols-2" aria-label={isZh ? "核心特性" : "Features"}>
        {features.map((f) => {
          const Icon = f.icon;
          return (
            <Card key={f.title}>
              <CardHeader>
                <div className="mb-1 flex items-center gap-2">
                  <span className="inline-flex size-8 items-center justify-center rounded-lg bg-muted text-foreground">
                    <Icon className="size-4" />
                  </span>
                  <Badge variant="secondary">{f.tag}</Badge>
                </div>
                <CardTitle>{f.title}</CardTitle>
                <CardDescription className="leading-relaxed">
                  {f.desc}
                </CardDescription>
              </CardHeader>
            </Card>
          );
        })}
      </section>

      <CardFrame>
        <Card>
          <CardPanel className="flex flex-col items-start justify-between gap-4 py-6 sm:flex-row sm:items-center">
            <div className="space-y-1">
              <div className="flex items-center gap-2">
                <Badge variant="success">
                  {isZh ? "只读 HealthKit · 离线运行" : "Read-Only HealthKit · Offline"}
                </Badge>
              </div>
              <h2 className="font-heading text-lg font-semibold">
                {isZh
                  ? "你的健康与聆听数据，从未离开过你的设备"
                  : "Your listening history never leaves your device"}
              </h2>
              <p className="text-sm text-muted-foreground">
                {isZh
                  ? "无账号、无云同步、无第三方分析或广告 SDK。随时可在系统健康设置中撤销授权。"
                  : "No accounts, no cloud servers, and zero analytics SDKs. Revoke access anytime in iOS Health settings."}
              </p>
            </div>
            <Button variant="outline" render={<Link to="/privacy" />}>
              {isZh ? "阅读完整隐私政策" : "Read Privacy Policy"}
            </Button>
          </CardPanel>
        </Card>
      </CardFrame>
    </div>
  );
}
